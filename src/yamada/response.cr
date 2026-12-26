require "http/cookies"

module Yamada
  class Response
    getter status : Int32
    getter headers : Hash(String, String)
    @body : String?
    @body_io : IO?
    @body_consumed : Bool
    @cookies : HTTP::Cookies?

    def initialize(
      body : String = "",
      @status : Int32 = 200,
      @headers : Hash(String, String) = Hash(String, String).new,
    )
      @body = body
      @body_io = nil
      @body_consumed = false
    end

    def initialize(
      @body_io : IO,
      @status : Int32 = 200,
      @headers : Hash(String, String) = Hash(String, String).new,
    )
      @body = nil
      @body_consumed = false
    end

    def body : String
      if cached = @body
        return cached
      end

      io = @body_io || raise IO::Error.new("Response body stream has already been consumed")
      @body_io = nil
      @body_consumed = true
      begin
        @body = io.gets_to_end
      ensure
        io.close
      end
      @body || ""
    end

    def write_body(output : IO) : Nil
      if io = @body_io
        @body_io = nil
        @body_consumed = true
        begin
          IO.copy(io, output)
        ensure
          io.close
        end
      elsif body = @body
        output << body
      elsif @body_consumed
        raise IO::Error.new("Response body stream has already been consumed")
      end
    end

    def cookies : HTTP::Cookies
      @cookies ||= HTTP::Cookies.new
    end

    def cookies=(cookies : HTTP::Cookies) : HTTP::Cookies
      if current = @cookies
        unless current.same?(cookies)
          current.each { |cookie| cookies << cookie }
        end
      end
      @cookies = cookies
    end
  end
end
