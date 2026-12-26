require "../../spec_helper"

describe Yamada::Plugins::AcceptContentTypes do
  it "continues when the request accepts a configured content type" do
    app = Yamada::Application.new do
      install(Yamada::Plugins::AcceptContentTypes.new("application/json", "text/plain"))
      get("/") { |context| context.text("route reached") }
    end
    headers = HTTP::Headers{"Accept" => "application/json"}

    response = app.call(Yamada::Request.new("GET", "/", headers))

    response.status.should eq(200)
    response.body.should eq("route reached")
  end

  it "returns 406 without invoking the route when no content type matches" do
    app = Yamada::Application.new do
      install(Yamada::Plugins::AcceptContentTypes.new("application/json"))
      get("/") { |context| context.text("route should not run") }
    end
    headers = HTTP::Headers{"Accept" => "text/html"}

    response = app.call(Yamada::Request.new("GET", "/", headers))

    response.status.should eq(406)
    response.body.should eq("")
  end

  it "allows requests without an Accept header" do
    app = Yamada::Application.new do
      install(Yamada::Plugins::AcceptContentTypes.new("application/json"))
      get("/") { |context| context.text("route reached") }
    end

    response = app.call(Yamada::Request.new("GET", "/"))

    response.status.should eq(200)
    response.body.should eq("route reached")
  end
end
