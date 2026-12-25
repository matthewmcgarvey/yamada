require "../spec_helper"

describe Yamada::Request do
  it "normalizes the HTTP method and retains request data" do
    request = Yamada::Request.new(
      "post",
      "/items",
      {"Content-Type" => "application/json"},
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
end
