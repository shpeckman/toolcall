require "mcp"
require "../toolcall"

# Offers the tools of an MCP server, named `name.tool`.
#
# ```
# ToolCall::MCP.new(app, "files", MCP::Server.new("npx", ["-y", "@modelcontextprotocol/server-filesystem", "/srv"]))
# ToolCall::MCP.new(app, "search", MCP::Server.new(url: "https://example.com/mcp"), credential: "SEARCH_TOKEN")
# ```
class ToolCall::MCP < ToolCall::Extension
  private class ServerTool < ToolCall::Tool
    def initialize(prefix : String, tool : ::MCP::Tool, @client : ::MCP::Client)
      @remote = tool.name
      super("#{prefix}.#{tool.name}", description: tool.description, inputs: tool.input_schema, outputs: tool.output_schema)
    end

    def call(arguments : Hash(String, JSON::Any)) : JSON::Any
      @client.call(@remote, arguments, schema: inputs)
    end
  end

  private class ServerSource < ToolCall::Source
    def initialize(@prefix : String, @client : ::MCP::Client)
    end

    def tools : Array(Tool)
      @client.tools.map { |tool| ServerTool.new(@prefix, tool, @client).as(Tool) }
    end

    def close : Nil
      @client.close
    end
  end

  # Programs start in *root*. *credential* names the bearer token in `Credentials` for a
  # server reached over HTTP; the extension then waits for that service.
  def initialize(ctx : Cordis::Context, name : String, server : ::MCP::Server, *, credential : String? = nil,
                 root : String | Path = Dir.current)
    if credential && server.url.nil?
      raise ConfigurationError.new("MCP server #{name}: credentials only apply to servers reached over HTTP")
    end
    server.check("MCP server #{name}")
    super(ctx, "mcp/#{name}", credential ? ["credentials"] : [] of String) do |context|
      credentials = context.credentials if credential
      client = ::MCP::Client.new(server, name: "MCP server #{name}", root: root, identity: {"toolcall-crystal", VERSION}) do |headers, _|
        next unless credentials && credential
        Guarded::HTTP.set_header(headers, "Authorization", "Bearer #{credentials.fetch(credential)}")
      end
      ServerSource.new(name, client).as(Source)
    end
  end
end
