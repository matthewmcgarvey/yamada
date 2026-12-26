require "../spec_helper"

describe Yamada::Request do
  it "normalizes the HTTP method and retains request data" do
    request = Yamada::Request.new(
      "post",
      "/items",
      HTTP::Headers{"Content-Type" => "application/json"},
      %({"name":"book"}),
    )

    request.method.should eq("POST")
    request.path.should eq("/items")
    request.headers["Content-Type"].should eq("application/json")
    request.request_body.json(NamedTuple(name: String)).should eq({name: "book"})
  end

  it "parses decoded query parameters and preserves repeated values" do
    request = Yamada::Request.new("GET", "/search?q=crystal+lang&tag=a&tag=b")

    request.query_params["q"].should eq("crystal lang")
    request.query_params.fetch_all("tag").should eq(["a", "b"])
  end

  it "preserves repeated headers and compares names case-insensitively" do
    headers = HTTP::Headers.new
    headers.add("Accept", "text/plain")
    headers.add("Accept", "application/json")
    headers.add("Set-Cookie", "first=1")
    headers.add("Set-Cookie", "second=2")
    request = Yamada::Request.new("GET", "/", headers)

    request.headers.get?("accept").should eq(["text/plain", "application/json"])
    request.headers.get?("SET-cookie").should eq(["first=1", "second=2"])
  end

  it "parses incoming cookies from its headers" do
    headers = HTTP::Headers.new
    headers.add("Cookie", "session=abc")
    headers.add("Cookie", "theme=dark")
    request = Yamada::Request.new("GET", "/", headers)

    request.cookies["session"].value.should eq("abc")
    request.cookies["theme"].value.should eq("dark")
  end

  it "matches accepted media types, wildcards, and quality values" do
    headers = HTTP::Headers{
      "Accept" => "application/json;q=0.9, text/*;q=0.5, */*;q=0.1",
    }
    request = Yamada::Request.new("GET", "/", headers)

    request.accepts?("application/json").should be_true
    request.accepts?("text/plain").should be_true
    request.accepts?("image/png").should be_true
    request.negotiate_content_type("text/html", "application/json").should eq("application/json")
  end

  it "lets a more specific zero-quality range override a wildcard" do
    headers = HTTP::Headers{
      "Accept" => "application/*;q=0.8, application/problem+json;q=0, */*;q=0.1",
    }
    request = Yamada::Request.new("GET", "/", headers)

    request.accepts?("application/problem+json").should be_false
    request.accepts?("application/json").should be_true
  end

  it "accepts any content type when the Accept header is absent" do
    request = Yamada::Request.new("GET", "/")

    request.accepts?("application/json").should be_true
    request.negotiate_content_type("text/plain", "application/json").should eq("text/plain")
  end

end
