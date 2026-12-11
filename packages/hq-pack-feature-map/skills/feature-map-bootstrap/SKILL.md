---
name: feature-map-bootstrap
description: |
  Scaffold and populate a product feature map for any HQ company: creates
  companies/<co>/feature-map/ and feature-map.yaml, discovers the company's
  repos from its registry and manifest, fans out parallel area agents on each
  repo's origin default branch to create feature records with paths, surfaces,
  checks, and status, validates and indexes all records with the open-source
  feature-map Rust binary, and syncs the <co>-map search collection.
allowed-tools: Read, Write, Edit, Bash, Glob, Grep, Agent, AskUserQuestion
---

# Feature Map Bootstrap

Build or refresh a company's product feature map at `companies/<co>/feature-map/`.

Read `core/knowledge/public/feature-map/FORMAT.md` before writing records so every file follows the five-field format (`paths`, `surfaces`, `checks`, `status`, `last_check`) and the secret-safety rules.

## 0. Check for the `feature-map` binary

Verify the open-source MIT `feature-map` CLI ([`coreyepstein/feature-map`](https://github.com/coreyepstein/feature-map)) is on `PATH`:

```bash
command -v feature-map && feature-map --version
```

If `feature-map` is missing, stop and ask the user to install it with one of:

```bash
brew install coreyepstein/tap/feature-map
# or
curl -fsSL https://raw.githubusercontent.com/coreyepstein/feature-map/main/scripts/install.sh | bash
# or
cargo install feature-map
```

## 1. Resolve the target company

Determine `<co>` from the user's argument or the active session company (`bash core/scripts/hq-session.sh get company`). If no company is resolved, ask which company slug to bootstrap.

Verify `companies/<co>/` exists. Never move data or credentials from another company into `<co>`.

## 2. Discover the company's repos

Gather the company's active product repos from:

1. `companies/<co>/registry/resources/*.yaml` (entries with `type: repo` and `status: active`)
2. `companies/<co>/settings/` or `companies/manifest.yaml`
3. Any existing `companies/<co>/feature-map/feature-map.yaml` or `repos.md`

Confirm the in-scope repo list with the user if it is ambiguous or empty.

For each local repo checkout under `repos/`:

```bash
git -C <repo_path> fetch -q origin
git -C <repo_path> symbolic-ref refs/remotes/origin/HEAD
```

Always read code from `origin/<default-branch>` (`git -C <repo_path> show origin/<branch>:<path>` and `git -C <repo_path> ls-tree --name-only origin/<branch> <dir>/`), never from a dirty local working tree.

## 3. Scaffold `companies/<co>/feature-map/`

Create the directory skeleton if missing:

- `companies/<co>/feature-map/features/`
- `companies/<co>/feature-map/resources/` (optional runtime services, databases, and infra YAML nodes for Blast Radius in `feature-map view`)
- `companies/<co>/feature-map/state/`
- `companies/<co>/feature-map/view/`
- `companies/<co>/feature-map/feature-map.yaml` (multi-repo config mapping each in-scope repo slug to its relative path from `companies/<co>/feature-map/`, e.g. `../../../repos/private/<repo>`, with `map_dir: .` and optional `github_org` / `ignore` entries)
- `companies/<co>/feature-map/README.md` (short company-local guide pointing to `core/knowledge/public/feature-map/FORMAT.md` and `feature-map --config companies/<co>/feature-map/feature-map.yaml` commands)

Example `companies/<co>/feature-map/feature-map.yaml`:

```yaml
title: <Company> Feature Map
map_dir: .
repos:
  web-app:
    path: ../../../repos/private/web-app
  api:
    path: ../../../repos/private/api
```

## 4. Partition into areas and fan out parallel area agents

Group the product's user-visible capabilities into 4 to 12 logical areas (for example: `auth`, `billing`, `onboarding`, `workflows`, `messaging`, `analytics`, `admin`).

Launch parallel subagents (one per area) with these strict rules:

- Write one markdown file per user-visible feature at `companies/<co>/feature-map/features/<area>/<area>.<action>.md`.
- Inspect only `origin/<default-branch>` (never local working-tree state, never `.env`, secret, or credential files).
- Populate:
  - `id`, `name`, `area`, `owner` (`unknown` if not explicit), `primary_repo`, `repos`
  - `paths`: list of `{repo, prefix}` confirmed on the default branch (prefer folder prefixes ending in `/`)
  - `surfaces`: channel words plus `{kind, name}` entries (routes, screens, commands, skills, hooks, jobs, flags)
  - `checks`: real end-to-end checks, canaries, or soaks against real services (`{name, run}`), or `checks: none` (never list unit tests or mocked tests; put those in a `## Checks and tests` body section)
  - `status`: `unverified` (unless a real check has already been recorded), `idea`, `in-build`, `retired`, or `internal`
  - `depends_on`, `runs_on` (if resource files exist under `resources/`), `aliases`, `verified_at`, `verified_commit`
- Never write secret names, tokens, private hostnames, IPs, ports, connection strings, or env values into any record.

## 5. Validate, check overlaps, and build the lookup index

Run `feature-map` against `<co>` from the HQ root:

```bash
feature-map validate --config companies/<co>/feature-map/feature-map.yaml --reindex
feature-map overlaps --config companies/<co>/feature-map/feature-map.yaml
feature-map health --config companies/<co>/feature-map/feature-map.yaml
```

Fix any validation errors until `feature-map validate` exits 0. `validate --reindex` writes `companies/<co>/feature-map/state/fill-report.json` and atomically builds `companies/<co>/feature-map/index.json` (`feature-map-index.v1`).

## 6. Sync and embed the search collection

Register or refresh the company map search index:

```bash
hq index sync --embed -c <co>-map
```

(If `<co>-map` is not yet registered on an older `hq` CLI, register it first:
`qmd collection add <HQ_ROOT>/companies/<co> --name <co>-map --mask '{feature-map/features,feature-map/resources,registry/resources}/**/*.{md,yaml}'` and then run `qmd embed -c <co>-map`.)

## 7. Report completion

Summarize:

- Record count by area and status (`companies/<co>/feature-map/state/fill-report.json` and `feature-map health`)
- Overlap findings (`feature-map overlaps`)
- Path to the compiled lookup index (`companies/<co>/feature-map/index.json`)
- How to open the interactive graph viewer (`/feature-map-view <co>`) and optional MCP server (`feature-map mcp --config companies/<co>/feature-map/feature-map.yaml`)
