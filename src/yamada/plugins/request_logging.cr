module Yamada
  module Plugins
    # Writes one concise access-log line for each request handled by the app.
    class RequestLogging < Yamada::Plugin
      @mutex : Mutex

      def initialize(@output : IO = STDOUT)
        @mutex = Mutex.new
      end

      def wrap(next_handler : Yamada::Handler) : Yamada::Handler
        ->(context : Yamada::Context) do
          started_at = Time.instant
          response = next_handler.call(context)
          duration_ms = (Time.instant - started_at).total_milliseconds
          path = context.request.path.split('?', 2).first.gsub(/[\r\n]/, "_")
          line = "#{context.request.method} #{path} #{response.status} #{duration_ms.round(2)}ms\n"

          @mutex.synchronize do
            @output << line
            @output.flush
          end

          response
        end
      end
    end
  end
end
