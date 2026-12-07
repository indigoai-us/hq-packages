# hq-pack-feature-map

Company-agnostic product feature map for any HQ company.

One markdown file per thing a user, agent, or bot can do with your product. Ties every feature to its code prefixes (`paths`), user entry points (`surfaces`), real end-to-end checks (`checks`), lifecycle state (`status`), and latest check run (`last_check`).

## What is included

- **Format specification** (`knowledge/feature-map/FORMAT.md`): the five-field record schema, status rules, secret-safety rules, and worked examples.
- **Skills**:
  - `/feature-map-bootstrap`: scaffolds `companies/<co>/feature-map/`, discovers repos, fans out parallel area agents on default branches, builds `companies/<co>/policies/.governs-index.json`, and runs `hq index sync --embed -c <co>-map`.
  - `/feature-map-view`: launches the local interactive Sigma/Graphology map UI with the Health layer for any company via `hq-builder map view`.

All CLI tooling runs natively through `hq-builder` (`hq-builder-cli`, Rust binary — zero Python runtime dependencies).

## Install

From a local checkout:

```bash
hq install /path/to/hq-pack-feature-map
```

From git (once published):

```bash
hq install github:<owner>/hq-packages#packages/hq-pack-feature-map
```

## Quick start

1. Bootstrap a company's feature map:

   Run `/feature-map-bootstrap` (or pass the company slug, e.g. `/feature-map-bootstrap acme`).

2. Open the interactive Health-layer map view:

   Run `/feature-map-view` or start it directly:

   ```bash
   hq-builder map view --company <slug> --port 8790
   ```

3. Run the CLI tools against any company:

   ```bash
   hq-builder map validate --company <slug>
   hq-builder map link-rules --company <slug>
   hq-builder map index --company <slug>
   hq-builder map which <repo> <path> --company <slug>
   hq-builder map record-check <feature-id> "<check-name>" pass --by <who> --company <slug>
   ```

## Prerequisites

- `hq-builder` (`hq-builder-cli`, native Rust binary).
- `hq` CLI (`hqCore >= 15.0.0`).
