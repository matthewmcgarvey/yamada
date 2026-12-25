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
    request.body.should eq(%({"name":"book"}))
  end
end
