require "uri/params"
require "http/headers"
require "http/cookies"

module Yamada
  class Request
    getter method : String
    getter path : String
    getter headers : HTTP::Headers
    getter request_body : RequestBody
    getter query_params : URI::Params
    @cookies : HTTP::Cookies?

    def initialize(
      method : String,
      path : String,
      headers : HTTP::Headers = HTTP::Headers.new,
      body : String | IO | Nil = "",
    )
      @method = method.upcase
      @path = path
      @headers = headers
      content_type = headers.get?("Content-Type").try(&.first)
      @request_body = RequestBody.new(body, content_type)
      query = path.split('?', 2)[1]? || ""
      @query_params = URI::Params.parse(query)
    end

    def cookies : HTTP::Cookies
      @cookies ||= HTTP::Cookies.from_client_headers(@headers)
    end
  end
end
