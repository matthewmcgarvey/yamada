require "http/cookies"

module Yamada
  class Response
    getter status : Int32
    getter body : String
    getter headers : Hash(String, String)
    @cookies : HTTP::Cookies?

    def initialize(
      @body : String = "",
      @status : Int32 = 200,
      @headers : Hash(String, String) = Hash(String, String).new,
    )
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
