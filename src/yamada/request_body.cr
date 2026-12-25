require "json"
require "http/formdata"
require "uri/params"

module Yamada
  # Provides convenient representations of an incoming request body.
  class RequestBody
    @io : IO
    @raw : String?
    @content_type : String?
    @consumed : Bool

    def initialize(raw : String?, @content_type : String? = nil)
      raw ||= ""
      @io = IO::Memory.new(raw)
      @raw = raw
      @consumed = false
    end

    def initialize(@io : IO, @content_type : String? = nil)
      @raw = nil
      @consumed = false
    end

    def text : String
      raw
    end

    def json(type : T.class) : T forall T
      T.from_json(raw)
    end

    def json : JSON::Any
      JSON.parse(raw)
    end

    def form : URI::Params
      URI::Params.parse(raw)
    end

    # Streams each multipart part. A part's body IO is only valid inside the
    # block and should be consumed before it returns.
    def multipart(&block : HTTP::FormData::Part ->) : Nil
      content_type = @content_type || raise ArgumentError.new("Missing Content-Type for multipart request body")
      boundary = MIME::Multipart.parse_boundary(content_type) ||
                 raise ArgumentError.new("Missing multipart boundary in Content-Type")

      source = if cached = @raw
                 IO::Memory.new(cached)
               else
                 ensure_unconsumed
                 @consumed = true
                 @io
               end

      HTTP::FormData.parse(source, boundary) do |part|
        yield part
      end
    end

    def bytes : Slice(UInt8)
      raw.to_slice.dup
    end

    private def raw : String
      if cached = @raw
        cached
      else
        ensure_unconsumed
        @consumed = true
        @raw = @io.gets_to_end
      end
    end

    private def ensure_unconsumed : Nil
      raise IO::Error.new("Request body has already been consumed") if @consumed
    end
  end
end
