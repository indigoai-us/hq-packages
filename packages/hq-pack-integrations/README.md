# hq-pack-integrations

HQ content pack that wires HQ's dedicated Integrations Gateway MCP endpoint (`https://hq-mcp.hq.computer/mcp/integrations`) into Claude Code and Codex alongside the core HQ Marketplace connector (`https://hq-mcp.hq.computer/mcp/core`).

## Install with HQ CLI

```bash
hq install github:indigoai-us/hq-packages#packages/hq-pack-integrations
```

## Install as a Claude Code plugin

```bash
claude plugin marketplace add indigoai-us/hq-packages
claude plugin install hq-integrations@hq-packages
```

## Add in Claude.ai / Claude Desktop

Go to **Settings → Connectors → Add custom connector** and paste:

```
https://hq-mcp.hq.computer/mcp/integrations
```
