require "uri/params"

module Yamada
  class Request
    getter method : String
    getter path : String
    getter headers : Hash(String, String)
    getter body : String
    getter query_params : URI::Params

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
      query = path.split('?', 2)[1]? || ""
      @query_params = URI::Params.parse(query)
    end
  end
end
