# Feature Record Format

A feature record is one plain-markdown file with YAML frontmatter at:

- **HQ company workspace (multi-repo):** `companies/<company>/feature-map/features/<area>/<id>.md`, configured by `companies/<company>/feature-map/feature-map.yaml`
- **Single-repo workspace:** `.feature-map/features/<area>/<id>.md`

`id` is `<area>.<name>`, lowercase, stable, and never reused. `id` must match the filename stem, and `area` must match the parent folder name.

This format ties each feature record to its code (`paths`), how users reach it (`surfaces`), the real checks that prove it works (`checks`), its lifecycle state (`status`), and its latest check run (`last_check`). All validation, indexing, search, overlap detection, check recording, git diff reconciliation, MCP serving, and graph visualization are executed by the open-source MIT [`feature-map`](https://github.com/coreyepstein/feature-map) Rust binary.

## Core fields

| Field | Shape | Meaning |
|---|---|---|
| `paths` | list of `{repo, prefix}` (in single-repo mode `repo` may be omitted: `{prefix}` or `"src/..."`) | Where the feature's code lives. `repo` is a repo slug declared in `feature-map.yaml`. `prefix` is a folder ending in `/` or a single file, relative to the repo root. A changed file belongs to the feature when its path starts with a prefix (longest prefix wins). |
| `surfaces` | list; each entry is a channel word or `{kind, name}` | How someone reaches the feature. Channel words include `web`, `api`, `cli`, `mobile`, `desktop`, `skill`, `hook`, `bot`, `job`. Named entries use `{kind, name}` where `kind` is one of `command`, `route`, `screen`, `skill`, `hook`, `flag`, `job`, `other`. |
| `checks` | list of `{name, run}`, or the literal `none` | Real end-to-end runs, canaries, and soaks that prove the feature works against real services. `name` says what it proves. `run` is the command or workflow path (for example `.github/workflows/checkout-canary.yml`). |
| `status` | one word | `idea`, `in-build`, `live`, `unverified`, `retired`, or `internal`. See the status table below. |
| `last_check` | `{result, at, by, evidence}` | Most recent check run. `result` is `pass` or `fail`. `at` is UTC (`2026-12-05T14:00:00Z`). `by` is the person slug, agent, or bot that ran it. `evidence` is an optional `http(s)` URL (signed URLs and credentials are rejected). Leave `last_check` out until a check has run. Write it with `feature-map record-check` or `feature-map sync-checks`. |

## Standard metadata fields

Alongside the five core fields above, a feature record carries:

| Field | Meaning |
|---|---|
| `id`, `name`, `area` | Identity. `id` matches the filename stem; `area` matches the parent folder name. |
| `owner` | Named person or team slug, or `unknown`. |
| `primary_repo`, `repos` | Repository slug(s) where the feature lives. Auto-inferred in single-repo mode. |
| `files` | Optional short list of key entry points (`repo:path`, or `path` in single-repo mode). |
| `depends_on` | List of other feature ids this feature depends on. |
| `runs_on` | Optional list of runtime resource ids from `resources/<id>.yaml` this feature runs on. |
| `aliases` | Other names, commands, or legacy terms people use for the feature. |
| `shared_paths` | Optional list of `{repo, prefix}` entries this feature uses without owning. Never claims ownership; surfaces as "also used by" on the owner's index entry and feature card. |
| `projects` | Optional list of active project slugs currently building or changing the feature. |
| `merged_into` | On a `retired` record merged into another, the id of the live replacement record that holds its paths, surfaces, and checks. |
| `verified_at`, `verified_commit` | Date (`YYYY-MM-DD`) and `repo@sha` when the record was last verified against the default branch. |

## Status values

| Value | Meaning |
|---|---|
| `idea` | Planned or proposed. No code on the default branch. |
| `in-build` | Code is landing, but the feature is not finished or not released. |
| `live` | Released, and `last_check.result` is `pass`. |
| `unverified` | Code is on the default branch, and either `checks` is `none` or no passing run is recorded. |
| `retired` | Code is gone or the feature was removed. Keep the file; never delete it. |
| `internal` | Staff-only or internal capability. |

A record retired because it was merged into another carries `merged_into: <id>`, `paths: []`, and `checks: none`.

## HQ company configuration (`feature-map.yaml`)

Each HQ company keeps its own isolated map config at `companies/<company>/feature-map/feature-map.yaml`:

```yaml
title: Acme Platform
map_dir: .
github_org: acme
repos:
  web-app:
    path: ../../../repos/private/web-app
    github: acme/web-app
  billing-api:
    path: ../../../repos/private/billing-api
    github: acme/billing-api
authors:
  alice@acme.com: alice
  bob@acme.com: bob
ignore:
  - "*_generated.rs"
```

Pass `--config companies/<company>/feature-map/feature-map.yaml` to any `feature-map` CLI command (or set `FEATURE_MAP_CONFIG`). Relative paths in `map_dir` and `repos` resolve from the folder containing `feature-map.yaml`. When working inside a git worktree checked out from any mapped repo, `feature-map` follows the `.git` `gitdir:` pointer back to the parent repository so `which`, `sync-diff`, and hooks stay accurate.

## Optional runtime resources

Drop YAML files in `companies/<company>/feature-map/resources/<id>.yaml` to map services, databases, apps, infrastructure, or packages alongside features for Blast Radius analysis in `feature-map view`:

```yaml
id: postgres-primary
name: Primary Postgres
kind: database # service | database | app | infra | package
repo: billing-api
desc: Stores checkout sessions, invoices, and webhook events.
depends_on: []
```

Features link to resources with `runs_on: [postgres-primary]`.

## Recording a check result

Run `feature-map record-check` after a real check run completes:

```bash
feature-map record-check billing.checkout "checkout staging canary" pass \
  --evidence https://github.com/acme/billing-api/actions/runs/123456 \
  --by ci-canary \
  --reindex \
  --config companies/<company>/feature-map/feature-map.yaml
```

To sync check results automatically from recent GitHub Actions runs via `gh`:

```bash
feature-map sync-checks --config companies/<company>/feature-map/feature-map.yaml
```

Status transition rule:

| Result | Status before | Status after |
|---|---|---|
| `pass` | `unverified` | `live` |
| `fail` | `live` | `unverified` |
| either | `retired`, `idea`, `in-build`, `internal` | unchanged |

`feature-map record-check` refuses with a non-zero exit (writing nothing) when:

- the feature id is unknown or invalid
- the record does not list a check with that name, or has `checks: none`
- `--evidence` is not an `http` or `https` URL
- `--evidence` carries credentials (`user:pass@`), signed query parameters (`X-Amz-Signature`, `Signature`, `sig`, `token`, `key`, `access_token`, etc.), or secret-shaped strings
- the record file is a symlink or resolves outside `features/`

Never record a result on a real record for a run that did not happen. Pass `--features-dir <folder>` to test against a temporary copy.

## Common CLI commands

```bash
feature-map validate --config companies/<co>/feature-map/feature-map.yaml --reindex
feature-map index --config companies/<co>/feature-map/feature-map.yaml
feature-map health --config companies/<co>/feature-map/feature-map.yaml
feature-map overlaps --config companies/<co>/feature-map/feature-map.yaml
feature-map which <repo> <path> --config companies/<co>/feature-map/feature-map.yaml
feature-map search "<query>" --config companies/<co>/feature-map/feature-map.yaml
feature-map annotate <feature-id> --note "<note>" --config companies/<co>/feature-map/feature-map.yaml
feature-map sync-diff --config companies/<co>/feature-map/feature-map.yaml
feature-map sync-owners --config companies/<co>/feature-map/feature-map.yaml
feature-map audit --config companies/<co>/feature-map/feature-map.yaml
feature-map view --config companies/<co>/feature-map/feature-map.yaml --port 8790 --open
```

## Security invariant: what never goes in a record

Records are plain files shared across the company and indexed for AI agents. Never write any of these in frontmatter or body:

- credentials, API keys, tokens, private keys, or secret names / vault paths to secrets
- internal hostnames, private IP addresses, cloud account ids, or non-public bucket names
- port numbers, connection strings, or signed URLs
- environment variable values

A `run` line names the command or workflow path. If a check needs configuration, point at the repo's doc and stop there. `feature-map validate`, `feature-map annotate`, `feature-map record-check`, and `feature-map index` automatically reject or redact secret-shaped text.

## How to fill a record

1. Read code from the default branch on `origin`, never from a dirty local checkout:
   `git -C <repo> fetch origin`, find the default branch via `git -C <repo> symbolic-ref refs/remotes/origin/HEAD`, then inspect with `git -C <repo> show origin/<branch>:<path>` and `git -C <repo> ls-tree --name-only origin/<branch> <folder>/`.
2. Fill `paths`. Prefer a folder prefix ending in `/` over a long list of files. Use a single file only when the folder also holds other features. Confirm every prefix exists on the default branch.
3. If the code cannot be found, write `paths: []` and add one line to the body noting what was searched. Do not guess.
4. Fill `surfaces` with what a user opens or calls: routes, screens, commands, skills, hooks, flags, scheduled jobs.
5. Fill `checks` with real end-to-end runs, canaries, or soaks that run against real services. Never list unit tests or mocked tests as `checks`; put those in a `## Checks and tests` body section.
6. If no real check exists, write `checks: none` and `status: unverified`, and note in the body where you looked.
7. Set `status: live` only when `last_check.result` is `pass`.
8. Write `last_check` only from a run that actually happened.
9. Never open dotenv, credential, or secret files to fill a record.

## Worked examples

### Example 1: Live multi-repo feature with real check and resource

```yaml
---
id: billing.checkout
name: Hosted checkout
area: billing
status: live
owner: alex
primary_repo: web-app
repos:
  - web-app
  - billing-api
surfaces:
  - "web"
  - "api"
  - kind: route
    name: "POST /v1/checkout/sessions"
  - kind: screen
    name: "/checkout"
paths:
  - repo: web-app
    prefix: "src/features/checkout/"
  - repo: billing-api
    prefix: "src/handlers/checkout.ts"
shared_paths:
  - repo: web-app
    prefix: "src/auth/"
checks:
  - name: "checkout staging canary"
    run: "in billing-api: .github/workflows/checkout-canary.yml"
last_check:
  result: pass
  at: "2026-12-05T14:00:00Z"
  by: "ci-canary"
  evidence: "https://github.com/acme/billing-api/actions/runs/123456"
depends_on:
  - auth.session
runs_on:
  - postgres-primary
verified_at: "2026-12-05"
verified_commit: "billing-api@abc1234"
---

# Hosted checkout

Creates hosted checkout sessions and redirects customers to complete payment.
```

### Example 2: Unverified feature with no real end-to-end check yet

```yaml
---
id: exports.csv
name: CSV data export
area: exports
status: unverified
owner: unknown
primary_repo: web-app
repos:
  - web-app
surfaces:
  - "web"
  - kind: route
    name: "GET /v1/exports/csv"
paths:
  - repo: web-app
    prefix: "src/features/exports/csv.ts"
checks: none
depends_on: []
verified_at: "2026-12-05"
verified_commit: "web-app@def5678"
---

# CSV data export

Downloads filtered table rows as a CSV file.

## Checks and tests

Checked `tests/e2e/` and `.github/workflows/`; only mocked unit tests exist (`src/features/exports/csv.test.ts`).
```

### Example 3: Feature retired and merged into another

```yaml
---
id: billing.legacy-cart
name: Legacy cart flow
area: billing
status: retired
merged_into: billing.checkout
owner: alex
primary_repo: web-app
repos:
  - web-app
surfaces: []
paths: []
checks: none
depends_on: []
---

# Legacy cart flow

Replaced by `billing.checkout`.
```
