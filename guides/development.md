---
title: Development
description: Dependencies, naming and how the specs work
tags: [development]
---

# Development

```sh
shards install
crystal spec
```

- A `shard.override.yml`, which git ignores, can point to local checkouts of cordis, mcp and utcp.
- `src/toolcall.cr` and the files it requires must not depend on MCP or UTCP, only on `mcp/guarded` for errors.
- `src/toolcall/{mcp,utcp,openapi,cli}.cr` are required on their own. Within `ToolCall`, `MCP` and `UTCP` are the extensions. Write `::MCP` and `::UTCP` for the shards.

Do not run `crystal spec` twice at once with the same `CRYSTAL_CACHE_DIR`: both write the same program, and the specs start that program themselves as an MCP server.
