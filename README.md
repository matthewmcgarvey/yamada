# Yamada

A small HTTP framework for Crystal.

## Install

```yaml
# shard.yml
dependencies:
  yamada:
    github: matthewmcgarvey/yamada
```

```sh
shards install
```

## Quick start

```crystal
require "yamada"

app = Yamada.application do
  get("/") { |c| c.text("Hello!") }
  get("/users/:id") { |c| c.json({"id" => c.param("id")}) }

  route("/api") do
    get("/health") { |c| c.json({"status" => "ok"}) }
  end
end

app.listen("0.0.0.0", 3000)
```

## Requests and responses

```crystal
get("/search") do |c|
  c.json({"query" => c.query_param("q")})
end

post("/users") do |c|
  data = c.request_body.json
  c.json({"received" => data})
end

post("/form") do |c|
  name = c.request_body.form["name"]?
  c.text("Hello, #{name}")
end
```

`request_body` also supports `.text`, `.bytes`, `.json(Type)`, and streaming
multipart parts with `.multipart { |part| ... }`.

```crystal
get("/download") { |c| c.file("public/report.pdf") }
get("/old")      { |c| c.redirect("/new") }
```

## Route sets

```crystal
class UserRoutes < Yamada::RouteSet
  def register(app : Yamada::Application) : Yamada::Application
    app.route("/users") do
      get("/") { |c| c.text("users") }
    end
  end
end

app = Yamada::Application.new
app.mount(UserRoutes.new)
```

## Plugins

```crystal
install(Yamada::Plugins::RequestLogging.new) # method, path, status, duration
install(Yamada::Plugins::CSRFProtection.new)
```

CSRF checks allow safe methods. Unsafe requests need a same-origin `Origin` and
a non-empty `X-CSRF-Token` header. The header is a browser-enforced check, not a
secret token. The expected scheme defaults to HTTPS; use HTTP only for local
development:

```crystal
install(Yamada::Plugins::CSRFProtection.new(expected_scheme: "http"))
```

```crystal
route("/api") do
  install(Yamada::Plugins::AcceptContentTypes.new("application/json"))
  get("/") { |c| c.json({"ok" => true}) }
end
```

Application plugins run on matched and unmatched requests. Plugins installed
inside `route` apply to that group and its nested routes.

## Sessions

```crystal
install(Yamada::Plugins::Session.new(ENV.fetch("YAMADA_SESSION_SECRET")))

post("/login") do |c|
  c.session["user_id"] = "42"
  c.text("signed in")
end

get("/profile") do |c|
  c.text(c.session.get?("user_id", String) || "anonymous")
end
```

Use a private signing secret of at least 32 bytes. Cookie-backed sessions are
signed, not encrypted; cookies use `HttpOnly`, `Secure`, and `SameSite=Lax`.
Set `secure: false` only for local HTTP.

For server-side sessions:

```crystal
store = Yamada::Plugins::Session::InMemorySessionStorage.new
install(Yamada::Plugins::Session.new(storage: store))
```

The in-memory store is for tests and development. Implement
`Yamada::Plugins::Session::SessionStorage` for a persistent/shared backend.
Cookie-backed sessions can use authenticated encryption via `encryption:`.

## Errors and cookies

```crystal
on_exception(ArgumentError) do |c, error|
  c.text(error.message || "Bad request", 400)
end

get("/cookie") do |c|
  c.set_cookie("theme", "dark")
  c.text("cookie set")
end

get("/cookie/current") do |c|
  c.text(c.cookies["theme"]?.try(&.value) || "no theme")
end
```

## Development

```sh
crystal spec
```
