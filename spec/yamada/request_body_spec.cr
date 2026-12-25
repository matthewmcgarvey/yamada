require "../spec_helper"

describe Yamada::RequestBody do
  it "returns the body as text or bytes" do
    body = Yamada::RequestBody.new("hello")

    body.text.should eq("hello")
    String.new(body.bytes).should eq("hello")
  end

  it "does not read the IO until a representation is requested" do
    io = IO::Memory.new("lazy body")
    request = Yamada::Request.new("POST", "/", body: io)

    io.pos.should eq(0)
    request.request_body.text.should eq("lazy body")
    io.pos.should eq("lazy body".bytesize)
  end

  it "deserializes JSON into a generic JSON::Any" do
    body = Yamada::RequestBody.new(%({"name":"Crystal"}))

    payload = body.json

    payload["name"].as_s.should eq("Crystal")
  end

  it "deserializes JSON into a specified type" do
    body = Yamada::RequestBody.new(%({"name":"Crystal"}))

    payload = body.json(RequestPayload)

    payload.name.should eq("Crystal")
  end

  it "parses form data, including repeated values" do
    body = Yamada::RequestBody.new("name=Crystal+Lang&tag=a&tag=b")

    form = body.form

    form["name"].should eq("Crystal Lang")
    form.fetch_all("tag").should eq(["a", "b"])
  end

  it "streams multipart parts inside the block" do
    boundary = "YamadaBoundary"
    payload = "--#{boundary}\r\n" \
              "Content-Disposition: form-data; name=\"title\"\r\n" \
              "\r\n" \
              "hello\r\n" \
              "--#{boundary}--\r\n"
    io = IO::Memory.new(payload)
    request = Yamada::Request.new(
      "POST",
      "/upload",
      HTTP::Headers{"Content-Type" => "multipart/form-data; boundary=#{boundary}"},
      io,
    )
    parts = [] of Tuple(String, String)

    io.pos.should eq(0)
    request.request_body.multipart do |part|
      parts << {part.name, part.body.gets_to_end}
    end

    parts.should eq([{"title", "hello"}])
    io.pos.should eq(payload.bytesize)
  end
end

private struct RequestPayload
  include JSON::Serializable

  property name : String
end
