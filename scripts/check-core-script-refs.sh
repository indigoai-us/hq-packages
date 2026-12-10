#!/usr/bin/env bash
# Fail when a pack references an hq-core script that hq-core no longer ships.
#
# hq-core removes scripts over time (US-033 deleted the /deploy skill's
# deploy-api-request.sh, list-apps.sh and site-events.sh). A pack that still
# calls one by path keeps working on machines with an old leftover copy and
# breaks on every fresh install. This check reads every text file under
# packages/ and plugins/ (CHANGELOG.md files are history and are skipped) and
# finds:
#
#   1. Paths into hq-core's script folders: core/scripts/<...> and
#      .claude/skills/<skill>/scripts/<...> ending in .sh .py .mjs .cjs .js .ts.
#      Each must exist in hq-core, or be shipped by a pack in this repo
#      (packages/<p>/scripts/<name> installs as core/scripts/<name>;
#      packages/<p>/skills/<s>/scripts/<rest> as .claude/skills/<s>/scripts/<rest>).
#   2. Bare names of core scripts hq-core has retired (RETIRED below), which a
#      pack might join onto a folder at run time where rule 1 cannot see it.
#
# Limits: paths built from variables ("$HQ/core/scripts/$tool"), names without
# an extension, and copies under .agents/ or .codex/ are not seen. When hq-core
# retires another helper, add its name to RETIRED.
#
# Usage:
#   check-core-script-refs.sh [--core-list FILE] [--allow FILE] [REPO_ROOT]
#
#   --core-list FILE  hq-core file paths, one per line. Without it the script
#                     makes a blobless clone of $HQ_CORE_REPO (default
#                     https://github.com/indigoai-us/hq-core) at $HQ_CORE_REF
#                     (default: its default branch) and lists its files.
#   --allow FILE      lines "<repo-relative file> <reference>" that may stay
#                     (default: REPO_ROOT/tests/core-script-references.allow).
#                     '#' starts a comment.
#
# Exit 0 clean, 1 dangling references found, 2 usage or setup error.
set -uo pipefail

RETIRED=(deploy-api-request.sh list-apps.sh site-events.sh)

core_list="" allow="" root=""
while [ $# -gt 0 ]; do
  case "$1" in
    --core-list) core_list="${2:-}"; shift 2 ;;
    --allow) allow="${2:-}"; shift 2 ;;
    -h|--help) sed -n '2,36p' "$0"; exit 0 ;;
    -*) echo "unknown option: $1" >&2; exit 2 ;;
    *) root="$1"; shift ;;
  esac
done
[ -n "$root" ] || root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
root="$(cd "$root" && pwd)" || { echo "no such repo root" >&2; exit 2; }
[ -n "$allow" ] || allow="$root/tests/core-script-references.allow"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

if [ -z "$core_list" ]; then
  repo="${HQ_CORE_REPO:-https://github.com/indigoai-us/hq-core}"
  ref_args=()
  [ -n "${HQ_CORE_REF:-}" ] && ref_args=(--branch "$HQ_CORE_REF")
  cloned=0
  for _ in 1 2; do
    rm -rf "$work/hq-core"
    if git clone --quiet --depth 1 --filter=blob:none --no-checkout "${ref_args[@]+"${ref_args[@]}"}" "$repo" "$work/hq-core" 2>"$work/clone.err"; then
      cloned=1
      break
    fi
  done
  if [ "$cloned" -ne 1 ]; then
    echo "could not clone $repo to list hq-core's files:" >&2
    cat "$work/clone.err" >&2
    exit 2
  fi
  git -C "$work/hq-core" ls-tree -r --name-only HEAD >"$work/core.txt" || exit 2
  core_list="$work/core.txt"
fi
[ -s "$core_list" ] || { echo "hq-core file list is empty or missing: $core_list" >&2; exit 2; }

# Known files: hq-core, plus what packs in this repo install into those folders.
{
  cat "$core_list"
  for f in "$root"/packages/*/scripts/*; do
    [ -f "$f" ] && printf 'core/scripts/%s\n' "${f##*/}"
  done
  ( cd "$root" && find packages -path '*/skills/*/scripts/*' -type f 2>/dev/null ) \
    | sed -E 's#^packages/[^/]+/skills/#.claude/skills/#'
} | sort -u >"$work/known.txt"

[ -f "$allow" ] && sed -e 's/#.*//' -e 's/[[:space:]]*$//' "$allow" | awk 'NF == 2 { print $1 " " $2 }' >"$work/allow.txt"
touch "$work/allow.txt"

dirs=()
for d in packages plugins; do [ -d "$root/$d" ] && dirs+=("$d"); done
[ ${#dirs[@]} -gt 0 ] || { echo "no packages/ or plugins/ under $root" >&2; exit 2; }

# Bounded on both sides: hq-core/scripts/x.sh or mycore/scripts/x.sh is not
# core/scripts/x.sh, and settings.json is not settings.js.
path_re='(\.claude/skills/[A-Za-z0-9_.-]+/scripts|core/scripts)/[A-Za-z0-9_./-]*[A-Za-z0-9_-]\.(sh|py|mjs|cjs|js|ts)'
retired_re="$(printf '%s|' "${RETIRED[@]}" | sed -e 's/|$//' -e 's/\./\\./g')"

scan() { # ERE -> "file:line:match" lines; grep errors (exit > 1) fail the check
  ( cd "$root" && grep -rnoIE "$1" "${dirs[@]}" --exclude=CHANGELOG.md --exclude-dir=node_modules --exclude-dir=.git )
  local rc=$?
  [ "$rc" -le 1 ] || { echo "grep failed (exit $rc) while scanning $root" >&2; exit 2; }
}
scan "(^|[^A-Za-z0-9_.-])${path_re}([^A-Za-z0-9_]|$)" >"$work/paths.raw" || exit 2
sed -E "s#^([^:]+):([0-9]+):[^A-Za-z0-9_.-]?(${path_re}).*#\\1 \\2 \\3#" "$work/paths.raw" >"$work/paths.txt"
scan "(^|[^A-Za-z0-9_.-])($retired_re)([^A-Za-z0-9_-]|$)" >"$work/retired.raw" || exit 2
sed -E 's#^([^:]+):([0-9]+):[^A-Za-z0-9_.-]?([A-Za-z0-9_.-]+).*#\1 \2 \3#' "$work/retired.raw" >"$work/retired.txt"

failures=0
checked=0
while read -r file line ref; do
  [ -n "$ref" ] || continue
  checked=$((checked + 1))
  grep -qxF -- "$ref" "$work/known.txt" && continue
  grep -qxF -- "$file $ref" "$work/allow.txt" && continue
  printf 'FAIL %s:%s: %s is not in hq-core or any pack in this repo\n' "$file" "$line" "$ref" >&2
  failures=$((failures + 1))
done <"$work/paths.txt"
while read -r file line name; do
  [ -n "$name" ] || continue
  checked=$((checked + 1))
  grep -qxF -- "$file $name" "$work/allow.txt" && continue
  printf 'FAIL %s:%s: %s was removed from hq-core; use the supported path (for hq-deploy calls, hq deploy)\n' "$file" "$line" "$name" >&2
  failures=$((failures + 1))
done <"$work/retired.txt"

if [ "$failures" -gt 0 ]; then
  printf '%d dangling core script reference(s) out of %d checked\n' "$failures" "$checked" >&2
  exit 1
fi
printf 'ok: %d core script reference(s) checked, all present\n' "$checked"
