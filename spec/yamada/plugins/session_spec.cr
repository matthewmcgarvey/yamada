require "../../spec_helper"

private class ReverseSessionEncryption < Yamada::Plugins::SessionEncryption
  def encrypt(plaintext : String) : String
    plaintext.reverse
  end

  def decrypt(ciphertext : String) : String
    ciphertext.reverse
  end
end

describe Yamada::Plugins::Session do
  it "writes changed session data to a secure signed cookie" do
    app = Yamada::Application.new do
      install(Yamada::Plugins::Session.new("s" * 32))
      get("/") do |context|
        context.session["user_id"] = "42"
        context.text("saved")
      end
    end

    response = app.call(Yamada::Request.new("GET", "/"))
    cookie = response.cookies["yamada_session"]

    response.status.should eq(200)
    cookie.value.should contain(".")
    cookie.path.should eq("/")
    cookie.secure.should be_true
    cookie.http_only.should be_true
    cookie.samesite.should eq(HTTP::Cookie::SameSite::Lax)
    cookie.max_age.should_not be_nil
  end

  it "loads session values on a subsequent request" do
    app = Yamada::Application.new do
      install(Yamada::Plugins::Session.new("s" * 32, secure: false))
      get("/write") do |context|
        context.session["user_id"] = "42"
        context.text("saved")
      end
      get("/read") do |context|
        user_id = context.session.get?("user_id", String) || "missing"
        context.text(user_id)
      end
    end

    write_response = app.call(Yamada::Request.new("GET", "/write"))
    cookie = write_response.cookies["yamada_session"]
    headers = HTTP::Headers{"Cookie" => "#{cookie.name}=#{cookie.value}"}
    read_response = app.call(Yamada::Request.new("GET", "/read", headers))

    read_response.body.should eq("42")
    read_response.cookies["yamada_session"]?.should be_nil
  end

  it "encrypts the serialized data before signing and decrypts it after verification" do
    app = Yamada::Application.new do
      install(Yamada::Plugins::Session.new(
        "s" * 32,
        secure: false,
        encryption: ReverseSessionEncryption.new,
      ))
      get("/write") do |context|
        context.session["user_id"] = "42"
        context.text("saved")
      end
      get("/read") do |context|
        context.text(context.session.get?("user_id", String) || "missing")
      end
    end

    write_response = app.call(Yamada::Request.new("GET", "/write"))
    cookie = write_response.cookies["yamada_session"]
    encoded_payload = cookie.value.partition('.')[0]
    decoded_payload = Base64.decode_string(encoded_payload)
    headers = HTTP::Headers{"Cookie" => "#{cookie.name}=#{cookie.value}"}
    read_response = app.call(Yamada::Request.new("GET", "/read", headers))

    decoded_payload.should_not contain("\"user_id\"")
    read_response.body.should eq("42")
  end

  it "does not send a cookie until the session is modified" do
    app = Yamada::Application.new do
      install(Yamada::Plugins::Session.new("s" * 32))
      get("/") { |context| context.text(context.session.empty?.to_s) }
    end

    response = app.call(Yamada::Request.new("GET", "/"))

    response.body.should eq("true")
    response.cookies["yamada_session"]?.should be_nil
  end

  it "ignores tampered cookies and expires them" do
    app = Yamada::Application.new do
      install(Yamada::Plugins::Session.new("s" * 32))
      get("/write") do |context|
        context.session["user_id"] = "forged"
        context.text("saved")
      end
      get("/") do |context|
        context.text(context.session.get?("user_id", String) || "missing")
      end
    end

    original = app.call(Yamada::Request.new("GET", "/write"))
    value = original.cookies["yamada_session"].value
    tampered = value.sub(/\A./) { |first| first == "A" ? "B" : "A" }
    headers = HTTP::Headers{"Cookie" => "yamada_session=#{tampered}"}

    response = app.call(Yamada::Request.new("GET", "/", headers))

    response.body.should eq("missing")
    response.cookies["yamada_session"].expires.not_nil!.should be < Time.utc
  end

  it "expires the session cookie when the session is cleared" do
    app = Yamada::Application.new do
      install(Yamada::Plugins::Session.new("s" * 32, secure: false))
      get("/write") do |context|
        context.session["user_id"] = "42"
        context.text("saved")
      end
      get("/clear") do |context|
        context.session.clear
        context.text("cleared")
      end
    end
    write_response = app.call(Yamada::Request.new("GET", "/write"))
    cookie = write_response.cookies["yamada_session"]
    headers = HTTP::Headers{"Cookie" => "#{cookie.name}=#{cookie.value}"}

    response = app.call(Yamada::Request.new("GET", "/clear", headers))

    response.cookies["yamada_session"].expires.not_nil!.should be < Time.utc
  end

  it "requires a sufficiently long signing secret" do
    expect_raises(ArgumentError, "Session secret must be at least 32 bytes") do
      Yamada::Plugins::Session.new("short")
    end
  end
end
