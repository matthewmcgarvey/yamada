require "../spec_helper"

describe Yamada::Response do
  it "defaults to an empty successful response" do
    response = Yamada::Response.new

    response.status.should eq(200)
    response.body.should eq("")
    response.headers.should be_empty
  end

  it "retains its status, body, and headers" do
    response = Yamada::Response.new("created", 201, {"X-Example" => "yes"})

    response.status.should eq(201)
    response.body.should eq("created")
    response.headers["X-Example"].should eq("yes")
  end
end
