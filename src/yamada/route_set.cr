module Yamada
  # A reusable collection of routes that can be defined in a separate file
  # and mounted on an application.
  abstract class RouteSet
    abstract def register(application : Application) : Application
  end
end
