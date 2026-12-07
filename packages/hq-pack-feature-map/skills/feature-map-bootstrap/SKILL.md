---
name: feature-map-bootstrap
description: |
  Scaffold and populate a product feature map for any HQ company: creates
  companies/<co>/feature-map/, discovers the company's repos from its registry
  and manifest, fans out parallel area agents on each repo's origin default
  branch to create feature records with paths, surfaces, checks, and status,
  validates all records, builds companies/<co>/policies/.governs-index.json,
  and runs hq index sync --embed -c <co>-map.
allowed-tools: Read, Write, Edit, Bash, Glob, Grep, Agent, AskUserQuestion
---

# Feature Map Bootstrap

Build or refresh a company's product feature map at `companies/<co>/feature-map/`.

Read `core/knowledge/public/feature-map/FORMAT.md` before writing records so every file follows the five-field format (`paths`, `surfaces`, `checks`, `status`, `last_check`) and the secret-safety rules.

## 1. Resolve the target company

Determine `<co>` from the user's argument or the active session company (`bash core/scripts/hq-session.sh get company`). If no company is resolved, ask which company slug to bootstrap.

Verify `companies/<co>/` exists. Never move data or credentials from another company into `<co>`.

## 2. Scaffold `companies/<co>/feature-map/`

Create the directory skeleton if missing:

- `companies/<co>/feature-map/features/`
- `companies/<co>/feature-map/rules/`
- `companies/<co>/feature-map/state/`
- `companies/<co>/feature-map/view/`
- `companies/<co>/feature-map/README.md` (short company-local guide pointing to `core/knowledge/public/feature-map/FORMAT.md` and the pack tools)
- `companies/<co>/feature-map/repos.md` (with `## In scope` listing the company's active product repos)

## 3. Discover the company's repos

Gather the company's active product repos from:

1. `companies/<co>/registry/resources/*.yaml` (entries with `type: repo` and `status: active`)
2. `companies/<co>/settings/` or `companies/manifest.yaml`
3. Any existing `companies/<co>/feature-map/repos.md`

Confirm the `## In scope` repo list with the user if it is ambiguous or empty. Write the confirmed list to `companies/<co>/feature-map/repos.md`.

For each local repo checkout under `repos/`:

```bash
git -C <repo_path> fetch -q origin
git -C <repo_path> symbolic-ref refs/remotes/origin/HEAD
```

Always read code from `origin/<default-branch>` (`git -C <repo_path> show origin/<branch>:<path>` and `git -C <repo_path> ls-tree --name-only origin/<branch> <dir>/`), never from a dirty local working tree.

## 4. Partition into areas and fan out parallel area agents

Group the product's user-visible capabilities into 4–12 logical areas (for example: `auth`, `billing`, `onboarding`, `workflows`, `messaging`, `analytics`, `admin`).

Launch parallel subagents (one per area) with these strict rules:

- Write one markdown file per user-visible feature at `companies/<co>/feature-map/features/<area>/<area>.<action>.md`.
- Inspect only `origin/<default-branch>` (never local working-tree state, never `.env`, secret, or credential files).
- Populate:
  - `id`, `name`, `area`, `owner` (`unknown` if not explicit), `primary_repo`, `repos`
  - `paths`: list of `{repo, prefix}` confirmed on the default branch (prefer folder prefixes ending in `/`)
  - `surfaces`: channel words plus `{kind, name}` entries (routes, screens, commands, skills, hooks, jobs, flags)
  - `checks`: real end-to-end checks, canaries, or soaks against real services (`{name, run}`), or `checks: none` (never list unit tests or mocked tests; put those in a `## Checks and tests` body section)
  - `status`: `unverified` (unless a real check has already been recorded), `idea`, `in-build`, `retired`, or `internal`
  - `depends_on`, `runs_on` (if registry resources exist), `aliases`, `verified_at`, `verified_commit`
- Never write secret names, tokens, private hostnames, IPs, ports, connection strings, or env values into any record.

## 5. Validate, link rules, and build the governs index

Run `hq-builder map` against `<co>` from the HQ root:

```bash
hq-builder map validate --company <co>
hq-builder map link-rules --company <co>
hq-builder map index --company <co>
hq-builder map overlaps --company <co>
```

Fix any validation errors until `hq-builder map validate` exits 0.

## 6. Sync and embed the search collection

Register/refresh the company map search index:

```bash
hq index sync --embed -c <co>-map
```

(If `<co>-map` is not yet registered on an older `hq-cli`, register it first:
`qmd collection add <HQ_ROOT>/companies/<co> --name <co>-map --mask '{feature-map/features,registry/resources}/**/*.{md,yaml}'` and then run `qmd embed -c <co>-map`.)

## 7. Report completion

Summarize:

- Record count by area and status (`state/fill-report.json`)
- Path to the built governs index (`companies/<co>/policies/.governs-index.json`)
- How to open the interactive Health-layer view (`/feature-map-view --company <co>`)
