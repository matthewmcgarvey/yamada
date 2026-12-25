require "uri/params"

module Yamada
  class Request
    getter method : String
    getter path : String
    getter headers : Hash(String, String)
    getter request_body : RequestBody
    getter query_params : URI::Params

    def initialize(
      method : String,
      path : String,
      headers : Hash(String, String) = Hash(String, String).new,
      body : String | IO | Nil = "",
    )
      @method = method.upcase
      @path = path
      @headers = headers
      content_type = headers.find { |name, _| name.downcase == "content-type" }.try { |entry| entry[1] }
      @request_body = RequestBody.new(body, content_type)
      query = path.split('?', 2)[1]? || ""
      @query_params = URI::Params.parse(query)
    end
  end
end
