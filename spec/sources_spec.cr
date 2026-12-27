require "./spec_helper"

private def alive?(pid : Int64) : Bool
  Process.exists?(pid)
end

describe ToolCall::MCP do
  it "runs a server for as long as it is offered" do
    pid = 0_i64
    with_app do |app|
      ToolCall::MCP.new(app, "a", fake_server)
      ToolCall::MCP.new(app, "b", fake_server("legacy"))
      app.tools.call("a.echo", {n: 1}).should eq({"n" => 1})
      app.tools.call("b.b.dotted").should eq([1, 2])
      expect_raises(MCP::ToolError, "broken") { app.tools.call("a.fail") }
      expect_raises(ToolCall::InvalidArguments) { app.tools.call("a.echo", {n: "x"}) }
      pid = app.tools.call("a.env")["pid"].as_i64
      alive?(pid).should be_true
    end
    eventually { !alive?(pid) }
  end

  it "leaves no process when a name is taken" do
    file = File.tempname("pid")
    server = MCP::Server.new("sh", ["-c", %(echo $$ > "$0"; exec "$1"), file, Process.executable_path.not_nil!], env: {"MCP_FAKE_SERVER" => "modern"})
    with_app do |app|
      app.tools.register(add("a.env"))
      a = ToolCall::MCP.new(app, "a", server)
      a.error.should be_a(ToolCall::DuplicateTool)
      app.tools.all.size.should eq(1)
      eventually { !alive?(File.read(file).to_i64) }
    end
  ensure
    File.delete?(file) if file
  end

  it "leaves no process when disposed during startup" do
    file = File.tempname("pid")
    # Does not answer the first message, so that starting takes a while.
    server = MCP::Server.new("sh", ["-c", %(echo $$ > "$0"; exec "$1"), file, Process.executable_path.not_nil!], env: {"MCP_FAKE_SERVER" => "legacy-silent"})
    app = Cordis::Context.new
    tools = ToolCall::Tools.new(app)
    done = Channel(Nil).new(1)
    spawn do
      ToolCall::MCP.new(app, "a", server) rescue nil
      done.send(nil)
    end
    eventually { File.exists?(file) && !File.read(file).blank? }
    app.dispose
    done.receive
    eventually { !alive?(File.read(file).to_i64) }
    tools.all.should be_empty
  ensure
    File.delete?(file) if file
  end

  it "takes the token from the credentials" do
    fake = FakeMCPServer.new("modern")
    seen = [] of String?
    handler = ->(context : HTTP::Server::Context) do
      seen << context.request.headers["Authorization"]?
      answer = fake.answer(JSON.parse(context.request.body.not_nil!))
      context.response.content_type = "application/json"
      answer ? context.response.print(answer) : (context.response.status_code = 202)
      nil
    end
    with_http(handler) do |url|
      with_app do |app|
        a = ToolCall::MCP.new(app, "a", MCP::Server.new(url: url), credential: "KEY")
        a.active?.should be_false
        token = "one"
        ToolCall::Credentials.new(app) { |name| token if name == "KEY" }
        eventually { a.active? }
        token = "two"
        app.tools.call("a.echo")
        seen.first.should eq("Bearer one")
        seen.last.should eq("Bearer two")
        expect_raises(ToolCall::ConfigurationError) { ToolCall::MCP.new(app, "c", fake_server, credential: "KEY") }
      end
    end
  end
end

describe ToolCall::UTCP do
  it "offers the tools of manuals" do
    manual = UTCP::Manual.new([UTCP::Tool.new("hi", via: UTCP::Text.new("hello"), tags: ["greeting"])])
    with_app do |app|
      ToolCall::UTCP.new(app, "m", UTCP::Text.new(manual.to_json))
      app.tools.call("m.hi").should eq("hello")
      app.tools.tool?("m.hi").not_nil!.tags.should eq(["greeting"])
    end
  end

  it "keeps the manuals that work, and fails without any" do
    good = %({"name": "g", "call_template_type": "text", "content": #{UTCP::Manual.new([UTCP::Tool.new("hi", via: UTCP::Text.new("hello"))]).to_json.to_json}})
    bad = %({"name": "b", "call_template_type": "file", "file_path": "/nonexistent/manual.json"})
    with_app do |app|
      ToolCall::UTCP.new(app, UTCP::Config.from_json(%({"manual_call_templates": [#{good}, #{bad}]})), name: "some")
      app.tools.all.map(&.name).should eq(["g.hi"])
      none = ToolCall::UTCP.new(app, UTCP::Config.from_json(%({"manual_call_templates": [#{bad}]})), name: "none")
      none.error.should_not be_nil
    end
  end
end

describe ToolCall::OpenAPI do
  it "offers operations of a URL and of a file" do
    base = ""
    handler = ->(context : HTTP::Server::Context) do
      context.response.content_type = "application/json"
      if context.request.path == "/spec.json"
        context.response.print({openapi: "3.0.0", info: {title: "t", version: "1"}, servers: [{url: base}],
                                components: {securitySchemes: {key: {type: "apiKey", in: "header", name: "X-Key"}}},
                                paths: {"/pets/{id}": {get: {operationId: "pet", security: [{key: [] of String}], parameters: [{name: "id", in: "path", required: true, schema: {type: "integer"}}], responses: {"200": {description: "ok"}}}}}}.to_json)
      else
        context.response.print({path: context.request.path, key: context.request.headers["X-Key"]?}.to_json)
      end
      nil
    end
    with_http(handler) do |url|
      base = url
      file = File.tempfile("spec", ".json", &.print(HTTP::Client.get("#{url}/spec.json").body))
      with_app do |app|
        ToolCall::OpenAPI.new(app, "web", "#{url}/spec.json")
        ToolCall::OpenAPI.new(app, "disk", file.path)
        ToolCall::OpenAPI.new(app, "my-keyed", file.path, auth: UTCP::APIKeyAuth.new("a$b", "X-Key"))
        app.tools.all.map(&.name).should eq(%w(disk.pet my_keyed.pet web.pet))
        app.tools.call("my_keyed.pet", {id: 5}).should eq({"path" => "/pets/5", "key" => "a$b"})
      end
    ensure
      file.try &.delete
    end
  end
end

describe ToolCall::CLI do
  it "passes values on as they are" do
    with_app do |app|
      ToolCall::CLI.new(app, "show", %(printf %s "$SECRET"), env: {"SECRET" => "p$HOME${X}$"})
      app.tools.call("show").should eq("p$HOME${X}$")
    end
  end

  it "runs commands as a tool" do
    with_app do |app|
      ToolCall::CLI.new(app, "sum", "X=UTCP_ARG_a_UTCP_END", %(echo "$X $GREETING"), inputs: AddArgs, env: {"GREETING" => "hey"})
      app.tools.call("sum", {a: 1, b: 2}).should eq("1 hey")
      app.tools.all.map(&.name).should eq(["sum"])
      expect_raises(ToolCall::InvalidArguments) { app.tools.call("sum", {a: "$(id)", b: 2}) }
    end
  end
end
