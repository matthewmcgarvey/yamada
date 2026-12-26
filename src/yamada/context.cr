module Yamada
  class Context
    getter request : Request
    @response_cookies : HTTP::Cookies?
    @session : Session?
    @session_loader : Proc(Session)?

    def initialize(@request : Request, @params : Hash(String, String))
    end

    # Available when Yamada::Plugins::Session is installed.
    def session : Session
      if session = @session
        return session
      end

      loader = @session_loader || raise ArgumentError.new("No session plugin is installed for this request")
      session = loader.call
      @session = session
      @session_loader = nil
      session
    end

    def session=(session : Session) : Session
      @session = session
      @session_loader = nil
    end

    def defer_session(loader : Proc(Session)) : Nil
      @session_loader = loader
      nil
    end

    def cookies : HTTP::Cookies
      @request.cookies
    end

    def response_cookies? : HTTP::Cookies?
      @response_cookies
    end

    def request_body : RequestBody
      @request.request_body
    end

    def set_cookie(name : String, value : String) : HTTP::Cookie
      response_cookies[name] = value
    end

    def set_cookie(cookie : HTTP::Cookie) : HTTP::Cookie
      response_cookies << cookie
    end

    def delete_cookie(name : String, path : String? = nil, domain : String? = nil) : HTTP::Cookie
      cookie = HTTP::Cookie.new(
        name,
        "",
        path: path,
        expires: Time.utc - 1.year,
        domain: domain,
      )
      response_cookies << cookie
    end

    def clear_cookies(path : String? = nil, domain : String? = nil) : Nil
      @request.cookies.each do |cookie|
        delete_cookie(cookie.name, path, domain)
      end
      nil
    end

    private def response_cookies : HTTP::Cookies
      @response_cookies ||= HTTP::Cookies.new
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

    def accepts?(media_type : String) : Bool
      @request.accepts?(media_type)
    end

    def accepts_json? : Bool
      accepts?("application/json")
    end

    def accepts_html? : Bool
      accepts?("text/html")
    end

    def accepts_text? : Bool
      accepts?("text/plain")
    end

    def accepts_xml? : Bool
      accepts?("application/xml") || accepts?("text/xml")
    end

    def negotiate_content_type(*supported : String) : String?
      @request.negotiate_content_type(*supported)
    end

    def negotiate_content_type(supported : Array(String)) : String?
      @request.negotiate_content_type(supported)
    end

    def text(body : String, status : Int32 = 200) : Response
      Response.new(body, status, {"Content-Type" => "text/plain; charset=utf-8"})
    end

    def json(value, status : Int32 = 200) : Response
      body = value.to_json
      Response.new(body, status, {"Content-Type" => "application/json; charset=utf-8"})
    end

    def head(status : Int32 = 200, headers : Hash(String, String) = Hash(String, String).new) : Response
      Response.new("", status, headers)
    end

    def redirect(location : String, status : Int32 = 302) : Response
      raise ArgumentError.new("Redirect status must be in the 3xx range") unless status.in?(300..399)
      Response.new("", status, {"Location" => location})
    end

    def file(path : String, status : Int32 = 200, content_type : String? = nil) : Response
      file_path = File.expand_path(path, Dir.current)
      content_type ||= MIME.from_filename(file_path, "application/octet-stream")
      headers = {
        "Content-Type"   => content_type,
        "Content-Length" => File.size(file_path).to_s,
      }
      Response.new(File.open(file_path), status, headers)
    rescue File::NotFoundError
      Response.new("Not Found", 404, {"Content-Type" => "text/plain; charset=utf-8"})
    end
  end
end
