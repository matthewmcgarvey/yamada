module Yamada::Plugins
  # A process-local store suitable for tests and development, but not for
  # production deployments that need persistence or multiple app instances.
  class Session::InMemorySessionStorage < Session::SessionStorage
    @sessions : Hash(String, StoredSession)
    @mutex : Mutex

    def initialize
      @sessions = {} of String => StoredSession
      @mutex = Mutex.new
    end

    def open(
      context : Yamada::Context,
      cookie : CookieConfig,
    ) : SessionStorage::Request
      Request.new(self, context, cookie)
    end

    # These operations are also exposed for inspecting or seeding the
    # development store; Session uses the request-scoped handle above.
    def read(session_id : String) : StoredSession?
      @mutex.synchronize do
        if entry = @sessions[session_id]?
          if entry.expires_at > Time.utc
            entry
          else
            @sessions.delete(session_id)
            nil
          end
        end
      end
    end

    def write(session_id : String, data : String, expires_at : Time) : Nil
      @mutex.synchronize do
        @sessions[session_id] = StoredSession.new(data, expires_at)
      end
      nil
    end

    def delete(session_id : String) : Nil
      @mutex.synchronize { @sessions.delete(session_id) }
      nil
    end

    private class Request < SessionStorage::Request
      SESSION_ID_BYTES = 32

      @incoming_cookie : String?
      @session_id : String?

      def initialize(
        @storage : InMemorySessionStorage,
        @context : Yamada::Context,
        @cookie : CookieConfig,
      )
        @incoming_cookie = @context.cookies[@cookie.name]?.try(&.value)
        @session_id = nil
      end

      def read : StoredSession?
        return unless session_id = @incoming_cookie
        unless valid_session_id?(session_id)
          @cookie.expire(@context)
          return
        end

        if stored = @storage.read(session_id)
          @session_id = session_id
          stored
        else
          @storage.delete(session_id)
          @cookie.expire(@context)
          nil
        end
      end

      def write(data : String, expires_at : Time) : Nil
        session_id = @session_id || Random::Secure.hex(SESSION_ID_BYTES)
        @storage.write(session_id, data, expires_at)
        @session_id = session_id
        @cookie.set(@context, session_id, expires_at)
      end

      def delete : Nil
        if session_id = @session_id
          @storage.delete(session_id)
        end
        @cookie.expire(@context) if @incoming_cookie
        @session_id = nil
        nil
      end

      private def valid_session_id?(session_id : String) : Bool
        session_id.bytesize == SESSION_ID_BYTES * 2 &&
          session_id.each_char.all? { |char| char.in?('0'..'9') || char.in?('a'..'f') }
      end
    end
  end
end
