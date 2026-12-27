---
title: Using tools
description: Sources, lifecycle, hooks, credentials and errors
tags: [tools, hooks]
---

# Using tools

## Sources

```crystal
ToolCall::MCP.new(app, "files", MCP::Server.new("npx", ["-y", "@modelcontextprotocol/server-filesystem", "/srv"]))
ToolCall::UTCP.new(app, "utcp.json")
ToolCall::UTCP.new(app, "weather", UTCP::HTTP.new("https://example.com/utcp"))
ToolCall::OpenAPI.new(app, "pets", "pets.json", auth: UTCP::APIKeyAuth.new(key, "X-Key"))
ToolCall::CLI.new(app, "git_log", "git log --oneline -n UTCP_ARG_count_UTCP_END", inputs: LogArgs)
```

Tools are named `name.tool`, except that `ToolCall::CLI` adds one tool called `name`. A name that is taken makes the whole extension fail.

`$NAME` is a variable only with `ToolCall::UTCP`, as described in the guides of utcp. Elsewhere values are used as they are.

- Calls to OpenAPI operations that need credentials fail unless `auth` is of the kind they ask for.
- The tools of a server or manual are read once, when the extension loads. Dispose the extension and create it again to pick up changes.

## Lifecycle

If the `tools` service exists, creating an extension waits until its tools are loaded. Otherwise it loads in the background once the service appears. When a service it needs goes away, its tools go too, and return with the service.

A failure is logged and does not affect others:

```crystal
files = ToolCall::MCP.new(app, "files", server)
files.error # => nil, or the exception
files.retry
files.dispose
```

The event `tools/changed` is emitted on the root context whenever tools come or go.

## Hooks

```crystal
app.tools.on_call do |call, following|
  raise "Refused" unless approved?(call.tool.name, call.arguments)
  following.call(call)
end
```

Hooks run in order around every call. They may change the arguments with `call.with`, change the result, or answer without passing the call on. Arguments are checked against the schema after the last hook.

## Credentials

```crystal
ToolCall::Credentials.new(app) { |name| ENV[name]? }
ToolCall::MCP.new(app, "search", MCP::Server.new(url: "https://example.com/mcp"), credential: "SEARCH_TOKEN")
```

The token is looked up for each request, so it can change. The extension waits until the `credentials` service exists. Only `ToolCall::MCP` uses this service so far.

## Errors

`ToolNotFound`, `InvalidArguments` with its `errors`, `DuplicateTool` and `ConfigurationError` derive from `ToolCall::Error`, as do the errors of mcp and utcp. Tools written in Crystal raise what they raise.

## Security

`ToolCall::MCP` with a program and `ToolCall::CLI` run commands as this user. Manuals and specifications from others are held to the rules in the security guide of utcp. Descriptions and results of tools are untrusted input too, for instance for a language model.

Results arrive as a whole; streaming is not supported, as it would bypass hooks that inspect results. Use utcp directly for streams.
