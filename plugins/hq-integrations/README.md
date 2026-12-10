# HQ Integrations Gateway Add-On Pack (Claude Code Plugin)

Adds HQ's governed third-party Integrations Gateway (`https://hq-mcp.hq.computer/mcp/integrations`) as an optional add-on pack alongside the core HQ Marketplace connector (`https://hq-mcp.hq.computer/mcp/core`).

## Install in Claude Code

```bash
claude plugin marketplace add indigoai-us/hq-packages
claude plugin install hq-integrations@hq-packages
```

Or add the remote MCP directly:

```bash
claude mcp add --transport http hq-integrations https://hq-mcp.hq.computer/mcp/integrations
```

## Install in Claude.ai / Claude Desktop

Go to **Settings → Connectors → Add custom connector** and enter:

```
https://hq-mcp.hq.computer/mcp/integrations
```

Sign in with the same HQ account you use for the core HQ connector.
