require "../../spec_helper"

describe Yamada::Plugins::RequestLogging do
  it "logs requests including unmatched paths without query strings" do
    output = IO::Memory.new
    app = Yamada::Application.new do
      install(Yamada::Plugins::RequestLogging.new(output))
      get("/ok") { |context| context.text("ok") }
    end

    app.call(Yamada::Request.new("GET", "/ok?token=private")).status.should eq(200)
    app.call(Yamada::Request.new("GET", "/missing")).status.should eq(404)

    lines = output.to_s.lines
    lines.size.should eq(2)
    lines[0].should match(/\AGET \/ok 200 [\d.]+ms\z/)
    lines[1].should match(/\AGET \/missing 404 [\d.]+ms\z/)
    output.to_s.should_not contain("private")
  end

  it "logs the status returned by an exception handler" do
    output = IO::Memory.new
    app = Yamada::Application.new do
      install(Yamada::Plugins::RequestLogging.new(output))
      on_exception { |context, _exception| context.text("handled", 422) }
      get("/") { |_context| raise "failed" }
    end

    app.call(Yamada::Request.new("GET", "/")).status.should eq(422)
    output.to_s.should match(/\AGET \/ 422 [\d.]+ms\n\z/)
  end
end
