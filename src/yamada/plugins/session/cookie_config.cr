module Yamada::Plugins
  struct Session::CookieConfig
    getter name : String
    getter path : String
    getter domain : String?
    getter secure : Bool

    def initialize(@name : String, @path : String, @domain : String?, @secure : Bool)
    end

    def set(context : Yamada::Context, value : String, expires_at : Time) : Nil
      max_age = expires_at - Time.utc
      raise ArgumentError.new("Session expiration must be in the future") if max_age <= Time::Span.zero

      context.set_cookie(
        HTTP::Cookie.new(
          @name,
          value,
          path: @path,
          domain: @domain,
          secure: @secure,
          http_only: true,
          samesite: HTTP::Cookie::SameSite::Lax,
          max_age: max_age,
        )
      )
      nil
    end

    def expire(context : Yamada::Context) : Nil
      context.set_cookie(
        HTTP::Cookie.new(
          @name,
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
  end
end
