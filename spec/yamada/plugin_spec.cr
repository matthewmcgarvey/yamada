require "../spec_helper"

describe Yamada::Plugin do
  it "wraps the matched route handler when installed in an application" do
    app = Yamada::Application.new do
      install(AddHeaderPlugin.new("X-Example", "yes"))
      get("/") { |context| context.text("hello") }
    end

    response = app.call(Yamada::Request.new("GET", "/"))

    response.body.should eq("hello")
    response.headers["X-Example"].should eq("yes")
  end
end

private class AddHeaderPlugin < Yamada::Plugin
  def initialize(@name : String, @value : String)
  end

  def wrap(next_handler : Yamada::Handler) : Yamada::Handler
    ->(context : Yamada::Context) do
      response = next_handler.call(context)
      response.headers[@name] = @value
      response
    end
  end
end
