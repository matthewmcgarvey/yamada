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

  it "streams an IO body to the output without materializing it first" do
    input = IO::Memory.new("streamed response")
    response = Yamada::Response.new(input)
    output = IO::Memory.new

    input.pos.should eq(0)
    response.write_body(output)

    output.to_s.should eq("streamed response")
  end

  it "adopts an assigned cookie collection" do
    response = Yamada::Response.new
    cookies = HTTP::Cookies.new
    cookies["session"] = "abc"

    response.cookies = cookies

    response.cookies.same?(cookies).should be_true
    response.cookies["session"].value.should eq("abc")
  end

  it "preserves cookies already set on the response when assigning a collection" do
    response = Yamada::Response.new
    response.cookies["existing"] = "one"
    cookies = HTTP::Cookies.new
    cookies["assigned"] = "two"

    response.cookies = cookies

    response.cookies["existing"].value.should eq("one")
    response.cookies["assigned"].value.should eq("two")
    response.cookies.same?(cookies).should be_true
  end
end
