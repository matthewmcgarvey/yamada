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
    @accept : Accept?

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
      @accept = nil
    end

    def cookies : HTTP::Cookies
      @cookies ||= HTTP::Cookies.from_client_headers(@headers)
    end

    def accepts?(media_type : String) : Bool
      accept.accepts?(media_type)
    end

    def negotiate_content_type(*supported : String) : String?
      negotiate_content_type(supported.to_a)
    end

    def negotiate_content_type(supported : Array(String)) : String?
      accept.negotiate(supported)
    end

    private def accept : Accept
      @accept ||= Accept.new(@headers)
    end
  end
end
