module Yamada
  class Request
    getter method : String
    getter path : String
    getter headers : Hash(String, String)
    getter body : String

    def initialize(
      method : String,
      path : String,
      headers : Hash(String, String) = Hash(String, String).new,
      body : String = "",
    )
      @method = method.upcase
      @path = path
      @headers = headers
      @body = body
    end
  end
end
