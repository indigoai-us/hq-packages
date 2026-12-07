# Feature record format

A feature record is one markdown file with YAML frontmatter at `companies/<company>/feature-map/features/<area>/<id>.md`. `id` is `<area>.<action>`, lowercase, stable, and never reused.

This format ties each feature record to its code (`paths`), how users reach it (`surfaces`), the real checks that prove it works (`checks`), its lifecycle state (`status`), and its latest check run (`last_check`).

## The five fields

| Field | Shape | Meaning |
|---|---|---|
| `paths` | list of `{repo, prefix}` | Where the feature's code lives. `repo` is a repo name from `repos.md`. `prefix` is a folder ending in `/` or a single file, relative to the repo root. A changed file belongs to the feature when its path starts with a prefix. |
| `surfaces` | list; each entry is a channel word or `{kind, name}` | How someone reaches the feature. Channel words include `web`, `api`, `cli`, `mobile`, `desktop`, `skill`, `hook`, `bot`, `job`. Named entries use `{kind, name}` where `kind` is one of `command`, `route`, `screen`, `skill`, `hook`, `flag`, `job`, `other`. |
| `checks` | list of `{name, run}`, or the literal `none` | The end-to-end runs, canaries, and soaks that prove the feature works against real services. `name` says what it proves. `run` is the command and repo to run it in, or for a scheduled check where it is defined and where its result is read. |
| `status` | one word | `idea`, `in-build`, `live`, `unverified`, `retired`, or `internal`. See the status table. |
| `last_check` | `{result, at, by, evidence}` | The most recent check run. `result` is `pass` or `fail`. `at` is a UTC time (`2026-12-05T14:00:00Z`). `by` is the person slug, agent, or bot that ran it. `evidence` is optional and one line: a CI run link, a report path, or what was seen. Leave `last_check` out until a check has run. Write it with `tools/record-check.py`. |

## Standard metadata fields

Alongside the five fields above, a feature record carries:

| Field | Meaning |
|---|---|
| `id`, `name`, `area` | Identity. `id` matches the filename stem; `area` matches the parent folder name. |
| `owner` | One named person or team slug, or `unknown`. |
| `primary_repo`, `repos` | Repo names from `repos.md`. |
| `files` | Optional short list of `repo:path` key entry points (usually falling under `paths`). |
| `depends_on` | List of other feature ids this feature depends on. |
| `runs_on` | Optional list of company registry resource ids (`companies/<company>/registry/resources/<id>.yaml`) this feature needs. |
| `aliases` | Other names, commands, or legacy terms people use for the feature. |
| `shared_paths` | Optional list of `{repo, prefix}` entries this feature uses without owning. Listed as "also used by" on the owner's index entry; never claims ownership. |
| `projects` | Optional list of active project ids currently building or changing the feature. |
| `merged_into` | On a `retired` record merged into another, the id of the live record that now holds its paths, surfaces, and checks. |
| `verified_at`, `verified_commit` | Date (`YYYY-MM-DD`) and `repo@sha` when the record was last verified against the default branch. |

## Status values

| Value | Meaning |
|---|---|
| `idea` | Planned or proposed. No code on the default branch. |
| `in-build` | Code is landing, but the feature is not finished or not released. |
| `live` | Released, and `last_check.result` is `pass`. |
| `unverified` | Code is on the default branch, and either `checks` is `none` or no passing run is recorded. |
| `retired` | The code is gone or the feature was removed. Keep the file; never delete it. |
| `internal` | Staff-only or internal capability. |

A record retired because it was merged into another carries `merged_into: <id>`, `paths: []`, and `checks: none`.

## Recording a check result

Run `record-check.py` after a real check run completes:

```bash
python3 core/packages/hq-pack-feature-map/tools/record-check.py --company <slug> <feature-id> "<check-name>" pass|fail [--evidence <url>] [--by <who>]
```

Status transition rule:

| Result | Status before | Status after |
|---|---|---|
| `pass` | `unverified` | `live` |
| `fail` | `live` | `unverified` |
| either | `retired`, `idea`, `in-build`, `internal` | unchanged |

The command refuses with one line and a non-zero exit (writing nothing) when:

- the feature id is unknown
- the record does not list a check with that name, or has `checks: none`
- `--evidence` is not an `http` or `https` link
- the link looks signed or carries a credential (`user:pass@`, `X-Amz-Signature`, `Signature`, `sig`, `token`, `key`, `access_token`, etc.)
- the record file is a symlink or resolves outside the `features/` folder

Never record a result on a real record for a run that did not happen. Use `--features-dir <folder>` to test against a temporary copy.

## What never goes in a record

Records are shared across the company and indexed for search. Never write any of these in frontmatter or body:

- credential references: secret names, key ids, token names, vault paths to secrets
- internal addresses: private hostnames, IP addresses, cloud account ids, non-public bucket names
- port numbers
- connection strings
- environment variable values

A `run` line names the command and the repo. If a check needs configuration, point at the repo's doc and stop there.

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

### Example 1: Feature with real check and multiple repos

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
checks:
  - name: "checkout staging canary"
    run: "in billing-api: npm run test:e2e -- tests/e2e/checkout.canary.test.ts"
last_check:
  result: pass
  at: "2026-12-05T14:00:00Z"
  by: "ci-canary"
  evidence: "https://github.com/acme/billing-api/actions/runs/123456"
depends_on:
  - auth.session
verified_at: "2026-12-05"
verified_commit: "billing-api@abc1234"
---

# Hosted checkout

Creates a hosted checkout session and redirects the customer to complete payment.
```

### Example 2: Feature with no real end-to-end check yet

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
