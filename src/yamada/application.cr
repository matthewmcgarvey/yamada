module Yamada
  class Application
    private struct Route
      getter method : String
      getter segments : Array(String)
      getter handler : Handler
      getter plugins : Array(Plugin)

      def initialize(
        @method : String,
        path : String,
        @handler : Handler,
        @plugins : Array(Plugin),
      )
        @segments = Application.path_segments(path)
      end
    end

    @routes : Array(Route)
    @plugins : Array(Plugin)
    @scoped_plugins : Array(Plugin)
    @route_depth : Int32
    @route_prefix : String

    def initialize
      @routes = [] of Route
      @plugins = [] of Plugin
      @scoped_plugins = [] of Plugin
      @route_depth = 0
      @route_prefix = ""
    end

    def install(plugin : Plugin) : self
      if @route_depth > 0
        @scoped_plugins << plugin
      else
        @plugins << plugin
      end
      self
    end

    def mount(route_set : RouteSet) : self
      route_set.register(self)
      self
    end

    def route(prefix : String, &)
      previous_prefix = @route_prefix
      previous_scoped_plugins = @scoped_plugins.dup
      @route_prefix = join_paths(previous_prefix, prefix)
      @route_depth += 1

      begin
        with self yield
      ensure
        @route_prefix = previous_prefix
        @scoped_plugins = previous_scoped_plugins
        @route_depth -= 1
      end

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
        route.plugins.reverse_each do |plugin|
          handler = plugin.wrap(handler)
        end
        @plugins.reverse_each do |plugin|
          handler = plugin.wrap(handler)
        end
        response = handler.call(context)
        if cookies = context.response_cookies?
          response.cookies = cookies
        end
        return response
      end

      Response.new("Not Found", 404, {"Content-Type" => "text/plain; charset=utf-8"})
    end

    # Starts a standard-library HTTP server and dispatches incoming requests.
    def listen(host : String = "0.0.0.0", port : Int32 = 3000) : Nil
      server = HTTP::Server.new do |http_context|
        request = http_context.request
        response = call(Request.new(request.method, request.path, request.headers, request.body))

        http_context.response.status_code = response.status
        response.headers.each do |name, value|
          http_context.response.headers[name] = value
        end
        response.cookies.each do |cookie|
          http_context.response.cookies << cookie
        end
        http_context.response.print(response.body)
      end
      server.bind_tcp(host, port)
      server.listen
    end

    private def add_route(method : String, path : String, handler : Handler) : self
      @routes << Route.new(
        method,
        join_paths(@route_prefix, path),
        handler,
        @scoped_plugins.dup,
      )
      self
    end

    private def join_paths(prefix : String, path : String) : String
      segments = (prefix.split('/') + path.split('/')).reject(&.empty?)
      "/#{segments.join("/")}"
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
