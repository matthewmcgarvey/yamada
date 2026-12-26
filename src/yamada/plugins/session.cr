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
    @cookie_config : CookieConfig

    private class RequestState
      @request_storage : SessionStorage::Request?
      @session : Yamada::Session?

      def initialize(
        @storage : SessionStorage,
        @context : Yamada::Context,
        @cookie : CookieConfig,
        @max_age : Time::Span,
      )
      end

      def load : Yamada::Session
        if session = @session
          return session
        end

        request_storage = @storage.open(@context, @cookie)
        @request_storage = request_storage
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
        @session = session
        session
      end

      def persist : Nil
        return unless session = @session
        return unless session.changed?

        request_storage = @request_storage.not_nil!
        if session.empty?
          request_storage.delete
        else
          request_storage.write(session.to_h.to_json, Time.utc + @max_age)
        end
        nil
      end

      private def decode_stored_session(data : String) : Yamada::Session?
        Yamada::Session.new(JSON.parse(data).as_h)
      rescue
        nil
      end
    end

    def initialize(
      @secret : String? = nil,
      @cookie_name : String = DEFAULT_COOKIE_NAME,
      @secure : Bool = true,
      @path : String = "/",
      @domain : String? = nil,
      @max_age : Time::Span = 30.days,
      @encryption : SessionEncryption? = nil,
      @storage : SessionStorage? = nil,
    )
      raise ArgumentError.new("Session max_age must be positive") if @max_age <= Time::Span.zero
      if @storage
        raise ArgumentError.new("Session encryption applies only to cookie-backed sessions") if @encryption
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
        request_state = RequestState.new(storage, context, @cookie_config, @max_age)
        context.defer_session(-> { request_state.load })

        response = next_handler.call(context)
        request_state.persist
        response
      end
    end
  end
end

require "./session/cookie_config"
require "./session/session_storage"
require "./session/in_memory_storage"
require "./session/cookie_storage"
