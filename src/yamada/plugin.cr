module Yamada
  # Plugins wrap a route handler, allowing cross-cutting behavior such as
  # logging, authentication, and response decoration.
  abstract class Plugin
    abstract def wrap(next_handler : Handler) : Handler
  end
end
