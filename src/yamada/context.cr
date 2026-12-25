module Yamada
  class Context
    getter request : Request
    getter request_body : RequestBody

    def initialize(@request : Request, @params : Hash(String, String))
      @request_body = RequestBody.new(@request.body)
    end

    def param(name : String) : String
      @params.fetch(name) { raise KeyError.new("Missing route parameter: #{name}") }
    end

    def query_param(name : String) : String?
      @request.query_params[name]?
    end

    def query_params : URI::Params
      @request.query_params
    end

    def text(body : String, status : Int32 = 200) : Response
      Response.new(body, status, {"Content-Type" => "text/plain; charset=utf-8"})
    end

    def json(value, status : Int32 = 200) : Response
      body = value.to_json
      Response.new(body, status, {"Content-Type" => "application/json; charset=utf-8"})
    end
  end
end
