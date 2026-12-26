module Yamada::Plugins
  # Factory for the request-scoped cookie storage handle.
  private class Session::CookieSessionStorage < Session::SessionStorage
    def initialize(
      @secret : String,
      @encryption : Session::SessionEncryption?,
    )
    end

    def open(
      context : Yamada::Context,
      cookie : Session::CookieConfig,
    ) : Session::SessionStorage::Request
      Request.new(context, cookie, @secret, @encryption)
    end
  end

  private class Session::CookieSessionStorage::Request < Session::SessionStorage::Request
    MAX_COOKIE_VALUE_BYTES = 3800

    @cookie_value : String?

    def initialize(
      @context : Yamada::Context,
      @cookie : Session::CookieConfig,
      @secret : String,
      @encryption : Session::SessionEncryption?,
    )
      @cookie_value = @context.cookies[@cookie.name]?.try(&.value)
    end

    def read : Session::StoredSession?
      value = @cookie_value
      return unless value
      return expire_cookie unless value.bytesize <= MAX_COOKIE_VALUE_BYTES

      payload, separator, signature = value.partition('.')
      return expire_cookie if separator.empty? || payload.empty? || signature.empty?
      return expire_cookie unless Crypto::Subtle.constant_time_compare(signature, signature_for(payload))

      serialized = Base64.decode_string(payload)
      serialized = @encryption.try(&.decrypt(serialized)) || serialized
      envelope = JSON.parse(serialized).as_h
      data = envelope["data"].as_h.to_json
      expires_at = Time.unix(envelope["expires_at"].as_i64)
      return expire_cookie if expires_at <= Time.utc

      Session::StoredSession.new(data, expires_at)
    rescue
      expire_cookie
    end

    def write(data : String, expires_at : Time) : Nil
      envelope = Hash(String, JSON::Any).new
      envelope["data"] = JSON::Any.new(JSON.parse(data).as_h)
      envelope["expires_at"] = JSON::Any.new(expires_at.to_unix)
      serialized = envelope.to_json
      encrypted = @encryption.try(&.encrypt(serialized)) || serialized
      payload = Base64.urlsafe_encode(encrypted, false)
      value = "#{payload}.#{signature_for(payload)}"
      raise ArgumentError.new("Session data exceeds the cookie size limit") if value.bytesize > MAX_COOKIE_VALUE_BYTES

      @cookie.set(@context, value, expires_at)
    end

    def delete : Nil
      expire_cookie
    end

    private def expire_cookie : Nil
      @cookie.expire(@context) if @cookie_value
      nil
    end

    private def signature_for(payload : String) : String
      OpenSSL::HMAC.hexdigest(:sha256, @secret, payload)
    end
  end
end
