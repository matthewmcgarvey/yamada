module Yamada
  module Plugins
    # Supplies encryption for the serialized session payload before signing.
    # Implementations should use authenticated encryption and manage their own keys.
    abstract class SessionEncryption
      abstract def encrypt(plaintext : String) : String
      abstract def decrypt(ciphertext : String) : String
    end

    # Stores JSON session data in a client-side cookie authenticated with HMAC.
    # Cookie contents are encrypted only when a SessionEncryption is supplied.
    class Session < Yamada::Plugin
      DEFAULT_COOKIE_NAME    = "yamada_session"
      MAX_COOKIE_VALUE_BYTES = 3800

      def initialize(
        @secret : String,
        @cookie_name : String = DEFAULT_COOKIE_NAME,
        @secure : Bool = true,
        @path : String = "/",
        @domain : String? = nil,
        @max_age : Time::Span = 30.days,
        @encryption : SessionEncryption? = nil,
      )
        raise ArgumentError.new("Session secret must be at least 32 bytes") if @secret.bytesize < 32
        raise ArgumentError.new("Session max_age must be positive") if @max_age <= Time::Span.zero
      end

      def wrap(next_handler : Yamada::Handler) : Yamada::Handler
        ->(context : Yamada::Context) do
          cookie_value = context.cookies[@cookie_name]?.try(&.value)
          decoded = cookie_value.try { |value| decode_cookie(value) }
          session = decoded || Yamada::Session.new
          context.session = session

          response = next_handler.call(context)

          if session.changed?
            if session.empty?
              expire_cookie(context) if cookie_value
            else
              expires_at = (Time.utc + @max_age).to_unix
              context.set_cookie(session_cookie(encode_cookie(session, expires_at), @max_age))
            end
          elsif cookie_value && decoded.nil?
            expire_cookie(context)
          end

          response
        end
      end

      private def session_cookie(value : String, max_age : Time::Span) : HTTP::Cookie
        HTTP::Cookie.new(
          @cookie_name,
          value,
          path: @path,
          domain: @domain,
          secure: @secure,
          http_only: true,
          samesite: HTTP::Cookie::SameSite::Lax,
          max_age: max_age,
        )
      end

      private def expire_cookie(context : Yamada::Context) : Nil
        context.set_cookie(
          HTTP::Cookie.new(
            @cookie_name,
            "",
            path: @path,
            expires: Time.utc - 1.year,
            domain: @domain,
            secure: @secure,
            http_only: true,
            samesite: HTTP::Cookie::SameSite::Lax,
            max_age: Time::Span.zero,
          )
        )
        nil
      end

      private def encode_cookie(session : Yamada::Session, expires_at : Int64) : String
        envelope = Hash(String, JSON::Any).new
        envelope["data"] = JSON::Any.new(session.to_h)
        envelope["expires_at"] = JSON::Any.new(expires_at)
        serialized = envelope.to_json
        encrypted = @encryption.try(&.encrypt(serialized)) || serialized
        payload = Base64.urlsafe_encode(encrypted, false)
        value = "#{payload}.#{signature_for(payload)}"
        raise ArgumentError.new("Session data exceeds the cookie size limit") if value.bytesize > MAX_COOKIE_VALUE_BYTES
        value
      end

      private def decode_cookie(value : String) : Yamada::Session?
        return if value.bytesize > MAX_COOKIE_VALUE_BYTES

        payload, separator, signature = value.partition('.')
        return if separator.empty? || payload.empty? || signature.empty?
        return unless Crypto::Subtle.constant_time_compare(signature, signature_for(payload))

        serialized = Base64.decode_string(payload)
        serialized = @encryption.try(&.decrypt(serialized)) || serialized
        envelope = JSON.parse(serialized).as_h
        data = envelope["data"].as_h
        expires_at = envelope["expires_at"].as_i64
        return if expires_at <= Time.utc.to_unix

        Yamada::Session.new(data)
      rescue
        nil
      end

      private def signature_for(payload : String) : String
        OpenSSL::HMAC.hexdigest(:sha256, @secret, payload)
      end
    end
  end
end
