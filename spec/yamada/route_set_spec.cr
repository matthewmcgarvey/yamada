require "../spec_helper"
require "../support/sample_routes"

describe Yamada::RouteSet do
  it "mounts routes registered by a separate route set" do
    app = Yamada::Application.new do
      mount(SampleRoutes.new)
    end

    response = app.call(Yamada::Request.new("GET", "/sample"))

    response.status.should eq(200)
    response.body.should eq("registered from another file")
  end
end
