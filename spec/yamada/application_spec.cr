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

  it "groups routes under a shared prefix" do
    app = Yamada::Application.new do
      route("/users") do
        get("/") { |context| context.text("Users index") }
      end
      route("/posts") do
        get("/") { |context| context.text("Posts index") }
      end
    end

    users_response = app.call(Yamada::Request.new("GET", "/users"))
    posts_response = app.call(Yamada::Request.new("GET", "/posts"))

    users_response.body.should eq("Users index")
    posts_response.body.should eq("Posts index")
  end

  it "supports nested route groups" do
    app = Yamada::Application.new do
      route("/users") do
        route("/:user_id/posts") do
          get("/") { |context| context.text("user:#{context.param("user_id")}") }
        end
      end
    end

    response = app.call(Yamada::Request.new("GET", "/users/42/posts"))

    response.status.should eq(200)
    response.body.should eq("user:42")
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

  it "adds cookies set in the context to the response" do
    app = Yamada::Application.new do
      get("/") do |context|
        context.set_cookie("theme", "dark")
        context.text("hello")
      end
    end

    response = app.call(Yamada::Request.new("GET", "/"))

    response.cookies["theme"].value.should eq("dark")
    response.headers.has_key?("Set-Cookie").should be_false
  end

  it "deletes a cookie by expiring a blank-valued cookie on the response" do
    app = Yamada::Application.new do
      get("/") do |context|
        context.delete_cookie("session", path: "/account")
        context.text("hello")
      end
    end

    response = app.call(Yamada::Request.new("GET", "/"))
    cookie = response.cookies["session"]
    expires = cookie.expires.not_nil!

    cookie.value.should eq("")
    cookie.path.should eq("/account")
    expires.should be < Time.utc - 364.days
    expires.should be > Time.utc - 366.days
  end

  it "clears all incoming cookies by expiring each one on the response" do
    app = Yamada::Application.new do
      get("/") do |context|
        context.clear_cookies(path: "/")
        context.text("hello")
      end
    end
    headers = HTTP::Headers.new
    headers.add("Cookie", "session=abc")
    headers.add("Cookie", "theme=dark")

    response = app.call(Yamada::Request.new("GET", "/", headers))

    response.cookies["session"].value.should eq("")
    response.cookies["theme"].value.should eq("")
    response.cookies["session"].path.should eq("/")
    response.cookies["theme"].path.should eq("/")
    response.cookies["session"].expires.not_nil!.should be < Time.utc
    response.cookies["theme"].expires.not_nil!.should be < Time.utc
  end
end
