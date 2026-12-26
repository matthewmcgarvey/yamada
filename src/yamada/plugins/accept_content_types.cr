module Yamada
  module Plugins
    # Rejects requests that don't accept any of the route's supported media types.
    class AcceptContentTypes < Yamada::Plugin
      @content_types : Array(String)

      def initialize(*content_types : String)
        @content_types = content_types.to_a
        raise ArgumentError.new("At least one content type is required") if @content_types.empty?
      end

      def wrap(next_handler : Yamada::Handler) : Yamada::Handler
        ->(context : Yamada::Context) do
          if context.negotiate_content_type(@content_types)
            next_handler.call(context)
          else
            Yamada::Response.new(status: 406)
          end
        end
      end
    end
  end
end
