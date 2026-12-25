module Yamada
  class Application
    private struct Route
      getter method : String
      getter segments : Array(String)
      getter handler : Handler

      def initialize(@method : String, path : String, @handler : Handler)
        @segments = Application.path_segments(path)
      end
    end

    @routes : Array(Route)
    @plugins : Array(Plugin)

    def initialize
      @routes = [] of Route
      @plugins = [] of Plugin
    end

    def install(plugin : Plugin) : self
      @plugins << plugin
      self
    end

    def get(path : String, &handler : Context -> Response) : self
      add_route("GET", path, handler)
    end

    def post(path : String, &handler : Context -> Response) : self
      add_route("POST", path, handler)
    end

    def put(path : String, &handler : Context -> Response) : self
      add_route("PUT", path, handler)
    end

    def patch(path : String, &handler : Context -> Response) : self
      add_route("PATCH", path, handler)
    end

    def delete(path : String, &handler : Context -> Response) : self
      add_route("DELETE", path, handler)
    end

    def call(request : Request) : Response
      request_segments = self.class.path_segments(request.path)

      @routes.each do |route|
        next unless route.method == request.method
        next unless route.segments.size == request_segments.size

        params = Hash(String, String).new
        matched = route.segments.each_with_index.all? do |segment, index|
          request_segment = request_segments[index]
          if segment.starts_with?(':')
            params[segment.byte_slice(1, segment.bytesize - 1)] = request_segment
            true
          else
            segment == request_segment
          end
        end
        next unless matched

        context = Context.new(request, params)
        handler = route.handler
        @plugins.reverse_each do |plugin|
          handler = plugin.wrap(handler)
        end
        return handler.call(context)
      end

      Response.new("Not Found", 404, {"Content-Type" => "text/plain; charset=utf-8"})
    end

    # Starts a standard-library HTTP server and dispatches incoming requests.
    def listen(host : String = "0.0.0.0", port : Int32 = 3000) : Nil
      server = HTTP::Server.new do |http_context|
        request = http_context.request
        headers = Hash(String, String).new
        request.headers.each do |name, value|
          headers[name] = value.join(", ")
        end
        body = request.body.try(&.gets_to_end) || ""
        response = call(Request.new(request.method, request.path, headers, body))

        http_context.response.status_code = response.status
        response.headers.each do |name, value|
          http_context.response.headers[name] = value
        end
        http_context.response.print(response.body)
      end
      server.bind_tcp(host, port)
      server.listen
    end

    private def add_route(method : String, path : String, handler : Handler) : self
      @routes << Route.new(method, path, handler)
      self
    end

    def self.path_segments(path : String) : Array(String)
      clean_path = path.split('?', 2).first
      clean_path.split('/').reject(&.empty?)
    end

    def self.new(&) : self
      app = new
      with app yield
      app
    end
  end
end
