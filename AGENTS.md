# toolcall

Tools from any source behind one Cordis service. See [README.md](README.md) for usage and [Writing an extension](guides/extensions.md).

- `src/toolcall.cr` and the files it requires must not depend on MCP or UTCP, only on `mcp/guarded` for errors.
- `src/toolcall/{mcp,utcp,openapi,cli}.cr` are required on their own. Within `ToolCall`, `MCP` and `UTCP` are the extensions; write `::MCP` and `::UTCP` for the shards.

## Development

```sh
shards install # a shard.override.yml can point to local checkouts
crystal spec
```

The MCP specs start the spec program itself as a server, see `spec/support/fake_mcp_server.cr` in the mcp shard. Do not run `crystal spec` twice at once with the same `CRYSTAL_CACHE_DIR`: both write the same program.

Update the relevant guide when changing public behavior.
