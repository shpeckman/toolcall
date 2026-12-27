require "json"
require "log"
require "cordis"
require "json-schema"
require "mcp/guarded"

# Offers tools from any source through one Cordis service.
#
# Extensions add tools to `Tools` without knowing each other. Each is required on its own:
# `toolcall/mcp`, `toolcall/utcp`, `toolcall/openapi` and `toolcall/cli`.
#
# ```
# app = Cordis::Context.new
# ToolCall::Tools.new(app)
# ToolCall::MCP.new(app, "time", MCP::Server.new("uvx", ["mcp-server-time"]))
# app.tools.call("time.get_current_time", {timezone: "Europe/Oslo"})
# app.dispose
# ```
module ToolCall
  VERSION = {{ `shards version "#{__DIR__}"`.chomp.stringify }}

  # :nodoc:
  Log = ::Log.for("toolcall")
end

require "./toolcall/errors"
require "./toolcall/tool"
require "./toolcall/function"
require "./toolcall/call"
require "./toolcall/tools"
require "./toolcall/credentials"
require "./toolcall/source"
require "./toolcall/extension"
