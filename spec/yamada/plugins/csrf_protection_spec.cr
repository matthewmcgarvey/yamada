require "../../spec_helper"

describe Yamada::Plugins::CSRFProtection do
  it "passes safe requests through without CSRF headers" do
    app = Yamada::Application.new do
      install(Yamada::Plugins::CSRFProtection.new(expected_scheme: "http"))
      get("/") { |context| context.text("safe request reached") }
    end

    response = app.call(Yamada::Request.new("GET", "/"))

    response.status.should eq(200)
    response.body.should eq("safe request reached")
    response.headers["X-CSRF-Token"]?.should be_nil
  end

  it "requires a matching Origin and non-empty custom header on unsafe requests" do
    app = Yamada::Application.new do
      install(Yamada::Plugins::CSRFProtection.new(expected_scheme: "http"))
      post("/") { |context| context.text("route reached") }
    end
    headers = HTTP::Headers{
      "Host"   => "example.test",
      "Origin" => "http://example.test",
    }

    app.call(Yamada::Request.new("POST", "/", headers)).status.should eq(403)

    headers["X-CSRF-Token"] = "any-non-empty-value"
    headers.delete("Origin")
    app.call(Yamada::Request.new("POST", "/", headers)).status.should eq(403)

    headers["Origin"] = "http://attacker.test"
    app.call(Yamada::Request.new("POST", "/", headers)).status.should eq(403)

    headers["Origin"] = "http://example.test"
    response = app.call(Yamada::Request.new("POST", "/", headers))

    response.status.should eq(200)
    response.body.should eq("route reached")
  end

  it "compares configured schemes and effective ports" do
    app = Yamada::Application.new do
      install(Yamada::Plugins::CSRFProtection.new(expected_scheme: "http"))
      post("/") { |context| context.text("route reached") }
    end
    headers = HTTP::Headers{
      "Host"         => "example.test:80",
      "Origin"       => "https://example.test",
      "X-CSRF-Token" => "present",
    }

    app.call(Yamada::Request.new("POST", "/", headers)).status.should eq(403)

    headers["Origin"] = "http://example.test"
    response = app.call(Yamada::Request.new("POST", "/", headers))

    response.status.should eq(200)
    response.body.should eq("route reached")
  end

  it "only accepts HTTP or HTTPS as the expected scheme" do
    expect_raises(ArgumentError, "CSRF expected_scheme must be http or https") do
      Yamada::Plugins::CSRFProtection.new(expected_scheme: "ftp")
    end
  end
end
