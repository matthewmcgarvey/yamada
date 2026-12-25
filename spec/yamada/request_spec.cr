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

end
