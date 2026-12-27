---
title: Writing an extension
description: How to offer tools from another source
tags: [extensions, extending]
---

# Writing an extension

Subclass `ToolCall::Tool` for the calls, `ToolCall::Source` for what they share, and pass a block that opens the source to `ToolCall::Extension`:

```crystal
class QueryTool < ToolCall::Tool
  def initialize(@database : DB::Database)
    super("db.query", description: "Runs a query", inputs: ToolCall::Tool.schema(QueryArgs))
  end

  def call(arguments : Hash(String, JSON::Any)) : JSON::Any
    # …
  end
end

class DatabaseSource < ToolCall::Source
  def initialize(@database : DB::Database)
  end

  def tools : Array(ToolCall::Tool)
    [QueryTool.new(@database).as(ToolCall::Tool)]
  end

  def close : Nil
    @database.close
  end
end

ToolCall::Extension.new(app, "database", requires: ["credentials"]) do |ctx|
  DatabaseSource.new(DB.open(ctx.credentials.fetch("DATABASE_URL"))).as(ToolCall::Source)
end
```

- The block runs again whenever a needed service returns. `close` is called once per opened source, also when registering its tools fails. If the block itself raises, it must release what it opened.
- The name must be unique among all services; the built-in extensions use `mcp/name`, `utcp/name`, `openapi/name` and `cli/name`.
- Tools may be called from several fibers at once.
- Extensions must not require each other. What they share belongs in a service.
