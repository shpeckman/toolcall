# Must come first: it may turn this program into a server.
require "../lib/mcp/spec/support/fake_mcp_server"
require "spec"
require "http/server"
require "../src/toolcall"
require "../src/toolcall/mcp"
require "../src/toolcall/utcp"
require "../src/toolcall/openapi"
require "../src/toolcall/cli"

Log.setup(:none)

struct AddArgs
  include JSON::Serializable
  getter a : Int32
  getter b : Int32
end

class TreeArgs
  include JSON::Serializable
  getter children : Array(TreeArgs)
end

def add(name = "add") : ToolCall::Tool
  ToolCall::Tool.define(name, AddArgs, description: "Adds two numbers") { |args| args.a + args.b }
end

def with_app(tools = true, &)
  app = Cordis::Context.new
  ToolCall::Tools.new(app) if tools
  begin
    yield app
  ensure
    app.dispose
  end
end

# Waits for what happens in the background.
def eventually(limit = 10.seconds, &) : Nil
  deadline = Time.instant + limit
  until yield
    fail "did not happen within #{limit}" if Time.instant > deadline
    sleep 5.milliseconds
  end
end

def fake_server(mode = "modern") : MCP::Server
  MCP::Server.new(Process.executable_path.not_nil!, env: {"MCP_FAKE_SERVER" => mode})
end

def with_http(handler : HTTP::Server::Context ->, &)
  server = HTTP::Server.new { |context| handler.call(context) }
  address = server.bind_tcp("127.0.0.1", 0)
  spawn { server.listen }
  Fiber.yield
  begin
    yield "http://127.0.0.1:#{address.port}"
  ensure
    server.close
  end
end
