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

  it "scopes plugins to a route group and its nested groups" do
    app = Yamada::Application.new do
      route("/users") do
        install(AddHeaderPlugin.new("X-Section", "users"))
        get("/") { |context| context.text("Users index") }

        route("/:user_id/posts") do
          get("/") { |context| context.text("User posts") }
        end
      end

      route("/posts") do
        get("/") { |context| context.text("Posts index") }
      end
    end

    users_response = app.call(Yamada::Request.new("GET", "/users"))
    nested_response = app.call(Yamada::Request.new("GET", "/users/42/posts"))
    sibling_response = app.call(Yamada::Request.new("GET", "/posts"))

    users_response.headers["X-Section"].should eq("users")
    nested_response.headers["X-Section"].should eq("users")
    sibling_response.headers.has_key?("X-Section").should be_false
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
