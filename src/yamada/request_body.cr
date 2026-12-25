require "json"
require "uri/params"

module Yamada
  # Provides convenient representations of an incoming request body.
  class RequestBody
    @io : IO
    @raw : String?

    def initialize(raw : String?)
      raw ||= ""
      @io = IO::Memory.new(raw)
      @raw = raw
    end

    def initialize(@io : IO)
      @raw = nil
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

    def bytes : Slice(UInt8)
      raw.to_slice.dup
    end

    private def raw : String
      if cached = @raw
        cached
      else
        @raw = @io.gets_to_end
      end
    end
  end
end
