module Yamada::Plugins
  class Session < Yamada::Plugin
    # Supplies encryption for the serialized session payload before signing.
    # Implementations should use authenticated encryption and manage their own keys.
    abstract class SessionEncryption
      abstract def encrypt(plaintext : String) : String
      abstract def decrypt(ciphertext : String) : String
    end

    # Stores JSON session data in a signed cookie, or in a supplied server-side
    # SessionStorage addressed by an opaque random cookie ID.
    DEFAULT_COOKIE_NAME = "yamada_session"
    CSRF_TOKEN_KEY      = "_yamada_csrf_token"
    CSRF_FORM_FIELD     = "_yamada_csrf_token"
    CSRF_HEADER_NAME    = "X-CSRF-Token"
    @cookie_config : CookieConfig

    def initialize(
      @secret : String? = nil,
      @cookie_name : String = DEFAULT_COOKIE_NAME,
      @secure : Bool = true,
      @path : String = "/",
      @domain : String? = nil,
      @max_age : Time::Span = 30.days,
      @encryption : SessionEncryption? = nil,
      @storage : SessionStorage? = nil,
      @csrf_protection : Bool = false,
    )
      raise ArgumentError.new("Session max_age must be positive") if @max_age <= Time::Span.zero
      if @storage
        raise ArgumentError.new("Session encryption applies only to cookie-backed sessions") if @encryption
        if @csrf_protection
          raise ArgumentError.new("Session CSRF protection requires cookie-backed session storage")
        end
      else
        secret = @secret || raise ArgumentError.new("A session secret is required for cookie-backed sessions")
        raise ArgumentError.new("Session secret must be at least 32 bytes") if secret.bytesize < 32
      end

      @cookie_config = CookieConfig.new(@cookie_name, @path, @domain, @secure)
    end

    def wrap(next_handler : Yamada::Handler) : Yamada::Handler
      ->(context : Yamada::Context) do
        storage = @storage || CookieSessionStorage.new(
          @secret.not_nil!,
          @encryption,
        )
        request_storage = storage.open(context, @cookie_config)
        stored = request_storage.read
        session = if stored
                    if loaded = decode_stored_session(stored.data)
                      loaded
                    else
                      request_storage.delete
                      Yamada::Session.new
                    end
                  else
                    Yamada::Session.new
                  end
        context.session = session

        csrf_token = csrf_token_for(context.request, session) if @csrf_protection
        if @csrf_protection && csrf_token.nil?
          Yamada::Response.new(
            "Forbidden",
            403,
            {"Content-Type" => "text/plain; charset=utf-8"},
          )
        else
          response = next_handler.call(context)

          if session.changed?
            if session.empty?
              request_storage.delete
            else
              request_storage.write(session.to_h.to_json, Time.utc + @max_age)
            end
          end

          response
        end
      end
    end

    private def decode_stored_session(data : String) : Yamada::Session?
      Yamada::Session.new(JSON.parse(data).as_h)
    rescue
      nil
    end

    private def csrf_token_for(request : Yamada::Request, session : Yamada::Session) : String?
      stored_token = session.get?(CSRF_TOKEN_KEY, String)
      if safe_method?(request.method)
        token = stored_token
        unless token && !token.empty?
          token = Random::Secure.hex(32)
          session[CSRF_TOKEN_KEY] = token
        end
        return token
      end

      submitted_token = submitted_csrf_token(request)
      return unless stored_token && submitted_token
      return unless Crypto::Subtle.constant_time_compare(stored_token, submitted_token)

      stored_token
    end

    private def submitted_csrf_token(request : Yamada::Request) : String?
      if token = request.headers[CSRF_HEADER_NAME]?
        return token
      end

      content_type = request.headers.get?("Content-Type").try(&.first)
      return unless content_type.try(&.downcase.starts_with?("application/x-www-form-urlencoded"))

      request.request_body.form[CSRF_FORM_FIELD]?
    rescue
      nil
    end

    private def safe_method?(method : String) : Bool
      method.in?("GET", "HEAD", "OPTIONS", "TRACE")
    end
  end
end

require "./session/cookie_config"
require "./session/session_storage"
require "./session/in_memory_storage"
require "./session/cookie_storage"
