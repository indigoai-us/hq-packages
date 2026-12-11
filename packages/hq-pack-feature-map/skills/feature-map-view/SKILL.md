---
name: feature-map-view
description: |
  Start the local interactive Feature Map UI (Sigma/Graphology constellation
  graph, Health layer, Coverage Gaps, and Blast Radius) for any HQ company
  using the open-source feature-map Rust binary.
allowed-tools: Bash, Read
---

# Feature Map View

Launch the local-only (`127.0.0.1`) interactive feature map viewer for any HQ company. All Graphology, Sigma, and font assets are bundled inside the `feature-map` binary with zero CDN requests.

## Prerequisites

Check that the open-source MIT `feature-map` binary ([`coreyepstein/feature-map`](https://github.com/coreyepstein/feature-map)) is installed:

```bash
command -v feature-map
```

If missing, install it first:

```bash
brew install coreyepstein/tap/feature-map
# or
curl -fsSL https://raw.githubusercontent.com/coreyepstein/feature-map/main/scripts/install.sh | bash
# or
cargo install feature-map
```

## Usage

Resolve the company slug `<co>` from the user's request or the active session (`bash core/scripts/hq-session.sh get company`).

Start the server from the HQ root:

```bash
feature-map view --config companies/<co>/feature-map/feature-map.yaml --port 8790 --open
```

If the company does not have a `feature-map.yaml` yet, pass `--map-dir` directly:

```bash
feature-map view --map-dir companies/<co>/feature-map --port 8790 --open
```

Options:

- `--config <path>`: path to `companies/<co>/feature-map/feature-map.yaml`
- `--map-dir <path>`: serve a feature-map directory directly
- `--port <N>`: TCP port on `127.0.0.1` (defaults to `8790`; tries `port..port+20`; `0` picks an ephemeral port)
- `--open`: open the viewer in the default browser after binding
- `--features-dir <folder>`: preview an alternate copy of `features/` without writing `positions.json`
- `--title "<Name>"`: custom page title in the header and browser tab

## Lenses and health checks

Inside the viewer, use `Cmd/Ctrl+K` to search and switch lenses:

- **Health**: check coverage by node color and ring style (`live` passing, `unverified` failing or missing checks, `idea`/`in-build`, `retired`)
- **Coverage Gaps**: highlights features with `checks: none` or missing verification
- **Blast Radius**: click any feature or runtime resource node (`resources/*.yaml`) to trace direct and transitive downstream impact

To record a real check result after running a check:

```bash
feature-map record-check <feature-id> "<check-name>" pass|fail \
  [--evidence <url>] [--by <who>] --reindex \
  --config companies/<co>/feature-map/feature-map.yaml
```

To sync check results from GitHub Actions runs via `gh`:

```bash
feature-map sync-checks --config companies/<co>/feature-map/feature-map.yaml
```
