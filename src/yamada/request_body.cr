require "json"
require "uri/params"

module Yamada
  # Provides convenient representations of an incoming request body.
  class RequestBody
    def initialize(@raw : String)
    end

    def text : String
      @raw
    end

    def json(type : T.class) : T forall T
      T.from_json(@raw)
    end

    def json : JSON::Any
      JSON.parse(@raw)
    end

    def form : URI::Params
      URI::Params.parse(@raw)
    end

    def bytes : Slice(UInt8)
      @raw.to_slice.dup
    end
  end
end
