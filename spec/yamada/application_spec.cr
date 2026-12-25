require "../spec_helper"

describe Yamada::Application do
  it "dispatches a request to a matching route" do
    app = Yamada::Application.new do
      get("/") { |context| context.text("Hello, world!") }
    end

    response = app.call(Yamada::Request.new("GET", "/"))

    response.status.should eq(200)
    response.body.should eq("Hello, world!")
    response.headers["Content-Type"].should eq("text/plain; charset=utf-8")
  end

  it "matches dynamic path segments and exposes them as params" do
    app = Yamada::Application.new do
      get("/users/:id") do |context|
        context.text("user:#{context.param("id")}")
      end
    end

    response = app.call(Yamada::Request.new("GET", "/users/42"))

    response.status.should eq(200)
    response.body.should eq("user:42")
  end

  it "matches query strings without including them in the route path" do
    app = Yamada::Application.new do
      get("/search") { |context| context.text("found") }
    end

    response = app.call(Yamada::Request.new("GET", "/search?q=crystal"))

    response.status.should eq(200)
    response.body.should eq("found")
  end

  it "does not match a route registered for another HTTP method" do
    app = Yamada::Application.new do
      get("/") { |context| context.text("hello") }
    end

    response = app.call(Yamada::Request.new("POST", "/"))

    response.status.should eq(404)
    response.body.should eq("Not Found")
  end

  it "returns 404 when no route matches" do
    app = Yamada::Application.new

    response = app.call(Yamada::Request.new("GET", "/missing"))

    response.status.should eq(404)
    response.body.should eq("Not Found")
  end
end
