require "yamada"

app = Yamada.application do
  install(Yamada::Plugins::RequestLogging.new)

  on_exception(JSON::ParseException) do |context, _error|
    context.text("Invalid JSON", 400)
  end

  get("/") do |context|
    context.text("Hello from Yamada!")
  end

  get("/hello/:name") do |context|
    context.json({"message" => "Hello, #{context.param("name")}!"})
  end

  get("/search") do |context|
    context.json({"query" => context.query_param("q")})
  end

  post("/echo") do |context|
    context.json(context.request_body.json)
  end
end

host = ENV["HOST"]? || "127.0.0.1"
port = (ENV["PORT"]? || "3000").to_i
app.listen(host, port)
