# hq-pack-feature-map

Company-agnostic product feature map for any HQ company (`HQ (hqforwork.com)`).

Repos organize software by files, folders, and services. A feature map organizes software by what a user, agent, or bot can actually do. Each feature is one plain-markdown file that ties the capability to its code prefixes (`paths`), user entry points (`surfaces`), real end-to-end checks (`checks`), lifecycle state (`status`), and latest check run (`last_check`).

All CLI commands, inline agent hooks, MCP tools, and the local interactive Sigma/Graphology graph viewer run through the open-source MIT [`feature-map`](https://github.com/coreyepstein/feature-map) Rust binary (single self-contained binary, zero Python or Node runtime dependencies).

## What is included

- **Format specification** (`knowledge/feature-map/FORMAT.md`): complete offline-portable reference for the five-field feature record schema, `feature-map.yaml` multi-repo config, runtime resource nodes, status transitions, secret-safety rules, and worked examples.
- **Skills**:
  - `/feature-map-bootstrap`: scaffolds `companies/<co>/feature-map/` with `feature-map.yaml`, discovers company repos, fans out parallel area agents on `origin/<default-branch>`, validates and indexes records with `feature-map`, and syncs the local `<co>-map` search collection.
  - `/feature-map-view`: launches the local-only (`127.0.0.1`) interactive Sigma/Graphology graph viewer with Health, Coverage Gaps, and Blast Radius lenses via `feature-map view`.

## Prerequisites

1. **HQ CLI** (`hqCore >= 15.0.0`).
2. **Public `feature-map` binary** ([`coreyepstein/feature-map`](https://github.com/coreyepstein/feature-map), MIT):

   Homebrew (macOS and Linux):

   ```bash
   brew install coreyepstein/tap/feature-map
   ```

   Shell installer (macOS and Linux):

   ```bash
   curl -fsSL https://raw.githubusercontent.com/coreyepstein/feature-map/main/scripts/install.sh | bash
   ```

   Cargo:

   ```bash
   cargo install feature-map
   ```

## Install this pack

From the HQ Marketplace:

```bash
hq install marketplace:feature-map
```

From a local checkout:

```bash
hq install /path/to/hq-pack-feature-map
```

## Quick start

1. Bootstrap a company's feature map:

   Run `/feature-map-bootstrap` (or pass a company slug such as `/feature-map-bootstrap acme`).

2. Open the interactive graph viewer:

   Run `/feature-map-view` or start it directly:

   ```bash
   feature-map view --config companies/<co>/feature-map/feature-map.yaml --port 8790 --open
   ```

3. Use `feature-map` commands against any company map:

   ```bash
   feature-map validate --config companies/<co>/feature-map/feature-map.yaml --reindex
   feature-map health --config companies/<co>/feature-map/feature-map.yaml
   feature-map overlaps --config companies/<co>/feature-map/feature-map.yaml
   feature-map which <repo> <path> --config companies/<co>/feature-map/feature-map.yaml
   feature-map search "<query>" --config companies/<co>/feature-map/feature-map.yaml
   feature-map record-check <feature-id> "<check-name>" pass --by <who> --reindex --config companies/<co>/feature-map/feature-map.yaml
   feature-map audit --config companies/<co>/feature-map/feature-map.yaml
   ```

4. Optional stdio MCP server (exposes `feature_map_search`, `feature_map_which`, `feature_map_get`, `feature_map_health`, `feature_map_validate`, `feature_map_annotate`, `feature_map_record_check`, `feature_map_audit`):

   ```bash
   feature-map mcp --config companies/<co>/feature-map/feature-map.yaml
   ```
