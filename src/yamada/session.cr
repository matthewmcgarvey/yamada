module Yamada
  # Mutable JSON-valued data for a signed-cookie session.
  class Session
    @values : Hash(String, JSON::Any)
    @changed : Bool

    def initialize(@values : Hash(String, JSON::Any) = Hash(String, JSON::Any).new)
      @changed = false
    end

    def [](key : String) : JSON::Any
      @values.fetch(key) { raise KeyError.new("Missing session key: #{key}") }
    end

    def []?(key : String) : JSON::Any?
      @values[key]?
    end

    def []=(key : String, value : T) : T forall T
      encoded_value = JSON.parse(value.to_json)
      unless @values[key]? == encoded_value
        @values[key] = encoded_value
        @changed = true
      end
      value
    end

    def get?(key : String, type : T.class) : T? forall T
      value = @values[key]?
      value.try { |item| T.from_json(item.to_json) }
    end

    def has_key?(key : String) : Bool
      @values.has_key?(key)
    end

    def delete(key : String) : JSON::Any?
      value = @values.delete(key)
      @changed = true if value
      value
    end

    def clear : Nil
      unless @values.empty?
        @values.clear
        @changed = true
      end
    end

    def empty? : Bool
      @values.empty?
    end

    def changed? : Bool
      @changed
    end

    def to_h : Hash(String, JSON::Any)
      @values.dup
    end
  end
end
