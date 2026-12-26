module Yamada::Plugins
  struct Session::StoredSession
    getter data : String
    getter expires_at : Time

    def initialize(@data : String, @expires_at : Time)
    end
  end

  # A configured storage creates request-scoped handles. The handle owns the
  # cookie lifecycle for its request; the storage may retain shared data.
  # `read` must return only valid, unexpired records and clear invalid cookies.
  abstract class Session::SessionStorage
    abstract def open(
      context : Yamada::Context,
      cookie : Session::CookieConfig,
    ) : Request

    abstract class Request
      abstract def read : StoredSession?
      abstract def write(data : String, expires_at : Time) : Nil
      abstract def delete : Nil
    end
  end
end
