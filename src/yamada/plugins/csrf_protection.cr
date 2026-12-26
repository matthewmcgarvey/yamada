module Yamada
  module Plugins
    # Checks unsafe requests using their Origin and a required custom header.
    class CSRFProtection < Yamada::Plugin
      DEFAULT_HEADER_NAME = "X-CSRF-Token"

      @expected_scheme : String

      def initialize(
        @header_name : String = DEFAULT_HEADER_NAME,
        expected_scheme : String = "https",
      )
        @expected_scheme = expected_scheme.downcase
        unless @expected_scheme.in?("http", "https")
          raise ArgumentError.new("CSRF expected_scheme must be http or https")
        end
      end

      def wrap(next_handler : Yamada::Handler) : Yamada::Handler
        ->(context : Yamada::Context) do
          if safe_method?(context.request.method) || valid_unsafe_request?(context.request)
            next_handler.call(context)
          else
            Yamada::Response.new(
              "Forbidden",
              403,
              {"Content-Type" => "text/plain; charset=utf-8"},
            )
          end
        end
      end

      private def valid_unsafe_request?(request : Yamada::Request) : Bool
        same_origin?(request) && csrf_header_present?(request)
      end

      private def csrf_header_present?(request : Yamada::Request) : Bool
        request.headers[@header_name]?.try { |value| !value.strip.empty? } || false
      end

      private def same_origin?(request : Yamada::Request) : Bool
        origin = request.headers["Origin"]?
        host = request.headers["Host"]?
        return false unless origin && host

        origin_uri = URI.parse(origin)
        request_uri = URI.parse("#{@expected_scheme}://#{host}")
        return false unless origin_uri.scheme.try(&.downcase) == @expected_scheme
        return false unless origin_uri.path.empty? && origin_uri.query.nil? && origin_uri.fragment.nil?
        return false unless origin_uri.host && request_uri.host

        origin_uri.host.not_nil!.downcase == request_uri.host.not_nil!.downcase &&
          effective_port(origin_uri) == effective_port(request_uri)
      rescue
        false
      end

      private def effective_port(uri : URI) : Int32
        uri.port || (@expected_scheme == "https" ? 443 : 80)
      end

      private def safe_method?(method : String) : Bool
        method.in?("GET", "HEAD", "OPTIONS", "TRACE")
      end
    end
  end
end
