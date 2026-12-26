require "../spec_helper"

describe Yamada::Context do
  it "provides route parameters" do
    context = Yamada::Context.new(
      Yamada::Request.new("GET", "/users/42"),
      {"id" => "42"},
    )

    context.param("id").should eq("42")
  end

  it "provides decoded query parameters" do
    context = Yamada::Context.new(
      Yamada::Request.new("GET", "/search?q=crystal+lang&tag=a&tag=b"),
      {} of String => String,
    )

    context.query_param("q").should eq("crystal lang")
    context.query_param("missing").should be_nil
    context.query_params.fetch_all("tag").should eq(["a", "b"])
  end

  it "exposes content negotiation helpers" do
    context = Yamada::Context.new(
      Yamada::Request.new(
        "GET",
        "/",
        HTTP::Headers{"Accept" => "application/json"},
      ),
      {} of String => String,
    )

    context.accepts?("application/json").should be_true
    context.negotiate_content_type("text/plain", "application/json").should eq("application/json")
    context.accepts_json?.should be_true
    context.accepts_html?.should be_false
  end

  it "provides helpers for common accepted content types" do
    headers = HTTP::Headers{
      "Accept" => "application/json, text/html, text/plain, text/xml",
    }
    context = Yamada::Context.new(
      Yamada::Request.new("GET", "/", headers),
      {} of String => String,
    )

    context.accepts_json?.should be_true
    context.accepts_html?.should be_true
    context.accepts_text?.should be_true
    context.accepts_xml?.should be_true
  end

  it "exposes incoming cookies" do
    headers = HTTP::Headers.new
    headers.add("Cookie", "session=abc")
    headers.add("Cookie", "theme=dark")
    context = Yamada::Context.new(
      Yamada::Request.new("GET", "/", headers),
      {} of String => String,
    )

    context.cookies["session"].value.should eq("abc")
    context.cookies["theme"].value.should eq("dark")
  end

  it "does not create an outgoing cookie jar unless a cookie is set" do
    context = Yamada::Context.new(Yamada::Request.new("GET", "/"), {} of String => String)

    context.response_cookies?.should be_nil

    context.set_cookie("theme", "dark")

    context.response_cookies?.not_nil!["theme"].value.should eq("dark")
  end

  it "exposes a request body reader" do
    context = Yamada::Context.new(
      Yamada::Request.new("POST", "/", body: "hello"),
      {} of String => String,
    )

    context.request_body.text.should eq("hello")
  end

  it "creates plain text responses" do
    context = Yamada::Context.new(Yamada::Request.new("GET", "/"), {} of String => String)

    response = context.text("hello", 201)

    response.status.should eq(201)
    response.body.should eq("hello")
    response.headers["Content-Type"].should eq("text/plain; charset=utf-8")
  end

  it "creates JSON responses" do
    context = Yamada::Context.new(Yamada::Request.new("GET", "/"), {} of String => String)

    response = context.json({"status" => "ok"})

    response.status.should eq(200)
    response.body.should eq(%({"status":"ok"}))
    response.headers["Content-Type"].should eq("application/json; charset=utf-8")
  end

  it "creates a bodyless response with a status and headers" do
    context = Yamada::Context.new(Yamada::Request.new("GET", "/"), {} of String => String)

    response = context.head(202, {"X-Job" => "queued"})

    response.status.should eq(202)
    response.body.should eq("")
    response.headers["X-Job"].should eq("queued")
  end

  it "creates a redirect response" do
    context = Yamada::Context.new(Yamada::Request.new("GET", "/old"), {} of String => String)

    response = context.redirect("/new")

    response.status.should eq(302)
    response.headers["Location"].should eq("/new")
    response.body.should eq("")
  end

  it "allows an explicit 3xx redirect status" do
    context = Yamada::Context.new(Yamada::Request.new("GET", "/old"), {} of String => String)

    response = context.redirect("/new", 301)

    response.status.should eq(301)
  end

  it "returns a file resolved relative to the current working directory" do
    context = Yamada::Context.new(Yamada::Request.new("GET", "/"), {} of String => String)

    response = context.file("README.md")

    response.status.should eq(200)
    response.body.should eq(File.read(File.join(Dir.current, "README.md")))
    response.headers["Content-Type"].should eq("text/markdown")
  end

  it "returns 404 for a missing file" do
    context = Yamada::Context.new(Yamada::Request.new("GET", "/"), {} of String => String)

    response = context.file("does-not-exist.txt")

    response.status.should eq(404)
  end
end
