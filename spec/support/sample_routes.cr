class SampleRoutes < Yamada::RouteSet
  def register(application : Yamada::Application) : Yamada::Application
    application.route("/sample") do
      get("/") { |context| context.text("registered from another file") }
    end
  end
end
