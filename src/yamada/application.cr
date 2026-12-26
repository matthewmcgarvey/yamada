module Yamada
  class Application
    private struct ExceptionHandlerEntry
      getter matcher : ExceptionMatcher?
      getter scope_depth : Int32
      getter order : Int32
      getter handler : ExceptionHandler

      def initialize(
        @matcher : ExceptionMatcher?,
        @scope_depth : Int32,
        @order : Int32,
        @handler : ExceptionHandler,
      )
      end

      def matches?(exception : Exception) : Bool
        @matcher.try(&.call(exception)) || @matcher.nil?
      end
    end

    private struct Route
      getter method : String
      getter segments : Array(String)
      getter handler : Handler
      getter plugins : Array(Plugin)
      getter exception_handlers : Array(ExceptionHandlerEntry)

      def initialize(
        @method : String,
        path : String,
        @handler : Handler,
        @plugins : Array(Plugin),
        @exception_handlers : Array(ExceptionHandlerEntry),
      )
        @segments = Application.path_segments(path)
      end
    end

    @routes : Array(Route)
    @plugins : Array(Plugin)
    @scoped_plugins : Array(Plugin)
    @exception_handlers : Array(ExceptionHandlerEntry)
    @scoped_exception_handlers : Array(ExceptionHandlerEntry)
    @exception_handler_order : Int32
    @route_depth : Int32
    @route_prefix : String

    def initialize
      @routes = [] of Route
      @plugins = [] of Plugin
      @scoped_plugins = [] of Plugin
      @exception_handlers = [] of ExceptionHandlerEntry
      @scoped_exception_handlers = [] of ExceptionHandlerEntry
      @exception_handler_order = 0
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

    def on_exception(&handler : ExceptionHandler) : self
      add_exception_handler(nil, handler)
    end

    def on_exception(exception_type : T.class, &handler : Context, T -> Response) : self forall T
      matcher = ->(exception : Exception) { exception.is_a?(T) }
      wrapped_handler = ->(context : Context, exception : Exception) do
        handler.call(context, exception.as(T))
      end
      add_exception_handler(matcher, wrapped_handler)
    end

    private def add_exception_handler(matcher : ExceptionMatcher?, handler : ExceptionHandler) : self
      @exception_handler_order += 1
      entry = ExceptionHandlerEntry.new(matcher, @route_depth, @exception_handler_order, handler)
      if @route_depth > 0
        @scoped_exception_handlers << entry
      else
        @exception_handlers << entry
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
      previous_scoped_exception_handlers = @scoped_exception_handlers.dup
      @route_prefix = join_paths(previous_prefix, prefix)
      @route_depth += 1

      begin
        with self yield
      ensure
        @route_prefix = previous_prefix
        @scoped_plugins = previous_scoped_plugins
        @scoped_exception_handlers = previous_scoped_exception_handlers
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

    def call(request : HTTP::Request) : Response
      path = request.path
      if query = request.query
        path = "#{path}?#{query}"
      end

      call(Request.new(request.method, path, request.headers, request.body))
    end

    def call(request : Request) : Response
      request_segments = self.class.path_segments(request.path)
      matched_route : Route? = nil
      matched_params = Hash(String, String).new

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

        matched_route = route
        matched_params = params
        break
      end

      context = Context.new(request, matched_params)
      route_handlers = matched_route.try(&.exception_handlers) || [] of ExceptionHandlerEntry
      route_handler : Handler
      if route = matched_route
        route_handler = route.handler
        route.plugins.reverse_each do |plugin|
          route_handler = plugin.wrap(route_handler)
        end
      else
        route_handler = ->(_context : Context) do
          Response.new("Not Found", 404, {"Content-Type" => "text/plain; charset=utf-8"})
        end
      end

      handler = ->(route_context : Context) do
        begin
          route_handler.call(route_context)
        rescue exception : Exception
          error_handler = exception_handler_for(exception, route_handlers)
          if error_handler
            error_handler.call(route_context, exception)
          else
            Response.new(
              "Internal Server Error",
              500,
              {"Content-Type" => "text/plain; charset=utf-8"},
            )
          end
        end
      end

      @plugins.reverse_each do |plugin|
        handler = plugin.wrap(handler)
      end

      begin
        response = handler.call(context)
      rescue exception : Exception
        error_handler = exception_handler_for(exception, route_handlers)
        response = if error_handler
                     error_handler.call(context, exception)
                   else
                     Response.new(
                       "Internal Server Error",
                       500,
                       {"Content-Type" => "text/plain; charset=utf-8"},
                     )
                   end
      end

      if cookies = context.response_cookies?
        response.cookies = cookies
      end
      response
    end

    # Starts a standard-library HTTP server and dispatches incoming requests.
    def listen(host : String = "0.0.0.0", port : Int32 = 3000) : Nil
      server = HTTP::Server.new do |http_context|
        response = call(http_context.request)

        http_context.response.status_code = response.status
        response.headers.each do |name, value|
          http_context.response.headers[name] = value
        end
        response.cookies.each do |cookie|
          http_context.response.cookies << cookie
        end
        response.write_body(http_context.response)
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
        @scoped_exception_handlers.dup,
      )
      self
    end

    private def exception_handler_for(
      exception : Exception,
      route_handlers : Array(ExceptionHandlerEntry),
    ) : ExceptionHandler?
      handlers = route_handlers + @exception_handlers
      scope_depths = handlers.map(&.scope_depth).uniq.sort.reverse

      scope_depths.each do |scope_depth|
        scoped_handlers = handlers
          .select { |entry| entry.scope_depth == scope_depth }
          .sort_by(&.order)

        scoped_handlers.each do |entry|
          return entry.handler if entry.matcher && entry.matches?(exception)
        end

        scoped_handlers.each do |entry|
          return entry.handler unless entry.matcher
        end
      end

      nil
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
