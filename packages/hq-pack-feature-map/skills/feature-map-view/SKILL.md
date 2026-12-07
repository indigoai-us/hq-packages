---
name: feature-map-view
description: |
  Start the local interactive Feature Map UI (Library, Sigma/Graphology Graph,
  and Health layer) for any HQ company.
allowed-tools: Bash, Read
---

# Feature Map View

Launch the local-only (`127.0.0.1`) interactive feature map viewer for any HQ company.

## Usage

Resolve the company slug `<co>` from the user's request or the active session (`bash core/scripts/hq-session.sh get company`).

Start the server from the HQ root:

```bash
hq-builder map view --company <co> --port 8790
```

Options:

- `--company <slug>` — target company under `companies/<slug>/feature-map/`
- `--port <N>` — starting port (defaults to `8790`; picks the next free port if taken)
- `--map-dir <path>` — serve a feature-map directory directly
- `--features-dir <folder>` — preview a temporary copy of `features/` without writing `positions.json`
- `--title "<Name>"` — custom display title in the header and browser tab

## Health layer

Switch to the **Health** layer in the Graph view to inspect check coverage:

- **Green:** last check passed (`live`)
- **Red:** last check failed (`unverified`)
- **Gray:** check listed, never run
- **Hollow ring:** `checks: none`
- **Dashed ring:** `idea` or `in-build`
- **Muted cross:** `retired`

To record a real check result after running a check:

```bash
hq-builder map record-check <feature-id> "<check-name>" pass|fail [--evidence <url>] [--by <who>] --company <co>
```
