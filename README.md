# Yamada

A small, Ktor-inspired HTTP framework for Crystal. The first iteration provides
a route DSL, path parameters, JSON/text responses, and composable plugins.

## Installation

Add the dependency to your `shard.yml`:

```yaml
dependencies:
  yamada:
    github: matthewmcgarvey/yamada
```

Then run `shards install`.

## Usage

```crystal
require "yamada"

app = Yamada.application do
  on_exception do |context, exception|
    context.text("Request failed: #{exception.message}", 500)
  end

  get("/") do |context|
    context.text("Hello, world!")
  end

  get("/users/:id") do |context|
    context.json({"id" => context.param("id")})
  end

  route("/posts") do
    get("/") { |context| context.text("Posts index") }
  end
end

app.listen("0.0.0.0", 3000)
```

For larger applications, put route sets in separate files and mount them:

```crystal
class UserRoutes < Yamada::RouteSet
  def register(app : Yamada::Application) : Yamada::Application
    app.route("/users") do
      get("/") { |context| context.text("Users index") }
    end
  end
end

app = Yamada::Application.new
app.mount(UserRoutes.new)
```

Install `Yamada::Plugins::AcceptContentTypes` in an application or route group to reject
requests that don't accept any configured response type:

```crystal
route("/api") do
  install(Yamada::Plugins::AcceptContentTypes.new("application/json"))
  get("/") { |context| context.json({"status" => "ok"}) }
end
```

Non-matching requests receive `406 Not Acceptable` without reaching the route.
Requests without an `Accept` header are allowed.

Install the session plugin to access session data in handlers. By default, data
is stored in a signed cookie:

```crystal
install(Yamada::Plugins::Session.new(ENV.fetch("YAMADA_SESSION_SECRET")))

post("/login") do |context|
  context.session["user_id"] = "42"
  context.text("signed in")
end

get("/profile") do |context|
  user_id = context.session.get?("user_id", String)
  context.text("user: #{user_id}")
end
```

Use a private, high-entropy signing secret of at least 32 bytes. By default,
session values are JSON-serialized into a signed, **not encrypted**, cookie.
To encrypt the payload before it is signed, provide a
`Yamada::Plugins::Session::SessionEncryption` implementation via `encryption:`. Use
authenticated encryption and manage its key separately from the signing secret;
the plugin verifies the signature before decrypting. The cookie defaults to
`HttpOnly`, `Secure`, `SameSite=Lax`, and a 30-day lifetime; pass `secure: false`
only for local plain-HTTP development. Changing the signing secret invalidates
existing sessions.

Pass a `Yamada::Plugins::Session::SessionStorage` implementation to store data
server-side instead. The cookie then contains only an opaque random session ID,
and no signing secret is needed:

```crystal
storage = Yamada::Plugins::Session::InMemorySessionStorage.new
install(Yamada::Plugins::Session.new(storage: storage))
```

`Yamada::Plugins::Session::InMemorySessionStorage` is thread-safe and useful for
tests and development, but is process-local, non-persistent, and unsuitable for
multi-instance production deployments. Implement
`Yamada::Plugins::Session::SessionStorage` to use a database, cache, or other
shared backend. A storage implementation opens a request-scoped handle that
reads, writes, and deletes session data while managing its cookie. Its `read`
must reject invalid or expired sessions. Server-side storage is not encrypted
by the plugin; configure at-rest protection in the storage backend if needed.

Install `Yamada::Plugins::CSRFProtection` to check unsafe requests without
requiring the session plugin:

```crystal
install(Yamada::Plugins::CSRFProtection.new)
```

Safe requests pass through without CSRF checks. Unsafe requests must have an
`Origin` matching the request's host and expected scheme, plus a non-empty
`X-CSRF-Token` request header. This header is a browser-enforced custom-header
check, not a secret token. The expected scheme defaults to HTTPS; set
`expected_scheme: "http"` only for local plain-HTTP development. Session cookies
are issued with `SameSite=Lax`; browsers do not send cookie attributes back in
requests, so the server cannot verify `SameSite` on an incoming cookie.

Install `Yamada::Plugins::RequestLogging` to write one access-log line per
request to standard output. Pass an `IO` to the constructor to choose another
destination. The log includes the method, path, status, and elapsed time; query
strings are omitted.

Routes currently support `GET`, `POST`, `PUT`, `PATCH`, and `DELETE`.
Use `context.head(status, headers)` to return a bodyless response with the
specified status and headers.
Redirect with `context.redirect("/new-path")`; the default status is 302, and
other 3xx statuses can be supplied explicitly.
Route handlers can modify response headers on the returned `Response`:

```crystal
get("/") do |context|
  response = context.text("Hello")
  response.headers["X-Request-Id"] = "abc123"
  response
end
```

Return a static file with `context.file("public/index.html")`. Relative paths
resolve from the process's current working directory; content types are inferred
from the filename, and missing files return 404. Files are streamed to the
response; reading `response.body` directly will materialize the stream.

Use `on_exception(ExceptionType) { |context, error| ... }` for a specific
exception class and an untyped `on_exception { ... }` as a fallback. Handlers
are tried in definition order within the current route group; typed handlers
are checked before that group's fallback. If none matches, lookup continues
through parent groups and then application-level handlers. Put subclass
handlers before parent-class handlers; the first matching typed handler wins.
If no handler matches, Yamada returns a generic `500 Internal Server Error`
response without exposing the exception details.
Path segments prefixed with `:` are exposed through `context.param(name)`.
Read query strings with `context.query_param(name)` (returns `nil` when absent)
or access all decoded values through `context.query_params`. Use
`context.accepts?(media_type)` to check `Accept` and
`context.negotiate_content_type(...)` to choose among supported types. Helpers
include `accepts_json?`, `accepts_html?`, `accepts_text?`, and `accepts_xml?`.
Incoming cookies are parsed on the request and exposed through `context.cookies`.
Set outgoing cookies with `context.set_cookie(name, value)` and expire them with
`context.delete_cookie(name, path: ..., domain: ...)`. Use
`context.clear_cookies(path: ..., domain: ...)` to expire all incoming cookies.
Path and domain should match the cookies’ original scope; parsing uses
`HTTP::Cookies`.
Read incoming bodies through `context.request_body`: use `.text`, `.json(Type)`,
`.form`, or `.bytes` for the desired representation. The underlying HTTP body
IO is read only when one of these methods is called, and its contents are
cached for subsequent conversions. Multipart data is streamed with
`context.request_body.multipart do |part| ... end`; consume each `part.body`
inside the block. Streaming multipart consumes the original body IO, so other
body representations cannot be read afterward unless the body was buffered
first.
Use `route(prefix) do ... end` to group routes under a shared path prefix;
groups can be nested.
Handlers return a `Yamada::Response`, usually created with `context.text` or
`context.json`. Plugins subclass `Yamada::Plugin` and wrap a route handler;
register them with `install(plugin)`. Application-level installs apply to all
routes; installs inside a `route` group apply only to that group and nested
groups, not to sibling sections.

The API is an early sketch and is not intended to be a drop-in port of Ktor.

## Development

Run the specs with `crystal spec`.

## Contributing

1. Fork it (<https://github.com/matthewmcgarvey/yamada/fork>)
2. Create your feature branch (`git checkout -b my-new-feature`)
3. Commit your changes (`git commit -am 'Add some feature'`)
4. Push to the branch (`git push origin my-new-feature`)
5. Create a new Pull Request

## Contributors

- [Matthew McGarvey](https://github.com/matthewmcgarvey) - creator and maintainer
