#!/usr/bin/env bash
set -euo pipefail
repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)

node - "$repo_root" <<'NODE'
const fs = require('node:fs');
const path = require('node:path');

const root = process.argv[2];
const expectedUrl = 'https://hq-mcp.hq.computer/mcp/integrations';

const marketplace = JSON.parse(
  fs.readFileSync(path.join(root, '.claude-plugin/marketplace.json'), 'utf8'),
);
const plugin = marketplace.plugins?.find((entry) => entry.name === 'hq-integrations');
if (!plugin || plugin.source !== './plugins/hq-integrations') {
  throw new Error('marketplace must source hq-integrations from ./plugins/hq-integrations');
}

const pluginDir = path.join(root, 'plugins/hq-integrations');
for (const file of [
  '.claude-plugin/plugin.json',
  '.mcp.json',
  'skills/hq-integrations/SKILL.md',
  'README.md',
]) {
  if (!fs.existsSync(path.join(pluginDir, file))) {
    throw new Error(`hq-integrations plugin is missing ${file}`);
  }
}

const pluginMeta = JSON.parse(
  fs.readFileSync(path.join(pluginDir, '.claude-plugin/plugin.json'), 'utf8'),
);
if (pluginMeta.name !== 'hq-integrations') {
  throw new Error(`expected plugin name hq-integrations, got ${pluginMeta.name}`);
}

const pluginMcp = JSON.parse(fs.readFileSync(path.join(pluginDir, '.mcp.json'), 'utf8'));
const pluginServer = pluginMcp.mcpServers?.['hq-integrations'];
if (!pluginServer || pluginServer.type !== 'http' || pluginServer.url !== expectedUrl) {
  throw new Error(
    `plugins/hq-integrations/.mcp.json must declare http server ${expectedUrl}`,
  );
}

const packDir = path.join(root, 'packages/hq-pack-integrations');
for (const file of [
  'package.yaml',
  'mcp/hq-integrations.json',
  'skills/hq-integrations-gateway/SKILL.md',
  'README.md',
]) {
  if (!fs.existsSync(path.join(packDir, file))) {
    throw new Error(`hq-pack-integrations is missing ${file}`);
  }
}

const packYaml = fs.readFileSync(path.join(packDir, 'package.yaml'), 'utf8');
if (!/^name:\s*hq-pack-integrations\s*$/m.test(packYaml)) {
  throw new Error('packages/hq-pack-integrations/package.yaml must declare name: hq-pack-integrations');
}

const packMcp = JSON.parse(
  fs.readFileSync(path.join(packDir, 'mcp/hq-integrations.json'), 'utf8'),
);
if (packMcp.type !== 'http' || packMcp.url !== expectedUrl) {
  throw new Error(`packages/hq-pack-integrations/mcp/hq-integrations.json must declare http ${expectedUrl}`);
}
for (const forbidden of ['command', 'args', 'env']) {
  if (forbidden in packMcp) {
    throw new Error(`http MCP manifest must not include ${forbidden}`);
  }
}

console.log('PASS hq-integrations marketplace plugin and content pack layout');
NODE
