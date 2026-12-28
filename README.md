# ToolCall

Offers tools from any source through one [Cordis](https://github.com/shpeckman/cordis) service. Extensions add tools without knowing each other, and take them away again when they stop.

| Require            | Tools from                                        |
|--------------------|---------------------------------------------------|
| `toolcall`         | Crystal blocks                                    |
| `toolcall/mcp`     | [MCP](https://github.com/shpeckman/mcp) servers   |
| `toolcall/utcp`    | [UTCP](https://github.com/shpeckman/utcp) manuals |
| `toolcall/openapi` | OpenAPI 2.0, 3.0 and 3.1 specifications           |
| `toolcall/cli`     | Bash commands                                     |

Only what is required is compiled in.

## Installation

```yaml
dependencies:
  toolcall:
    github: shpeckman/toolcall
```

Needs Crystal 1.21.0 or newer.

## Quick start

```crystal
require "toolcall"
require "toolcall/mcp"
require "toolcall/openapi"

struct AddArgs
  include JSON::Serializable
  getter a : Int32
  getter b : Int32
end

app = Cordis::Context.new
ToolCall::Tools.new(app)

app.tools.register(ToolCall::Tool.define("add", AddArgs, description: "Adds two numbers") { |args| args.a + args.b })
ToolCall::MCP.new(app, "time", MCP::Server.new("uvx", ["mcp-server-time"]))
ToolCall::OpenAPI.new(app, "petstore", "https://petstore3.swagger.io/api/v3/openapi.json")

app.tools.all.each { |tool| puts "#{tool.name}: #{tool.description}" }
app.tools.call("add", {a: 1, b: 2}) # => 3
app.tools.call("time.get_current_time", {timezone: "Europe/Oslo"})

app.dispose # removes all tools and ends the servers
```

## Guides

- [Using tools](guides/tools.md): sources, hooks, credentials and errors
- [Writing an extension](guides/extensions.md)
- [Development](guides/development.md)
