#!/usr/bin/env bash
# Packs must not reference hq-core scripts that hq-core no longer ships.
#
# 1. Behavior of scripts/check-core-script-refs.sh on small fixture repos: a
#    dangling path fails, a retired bare name fails, present and pack-shipped
#    scripts pass, CHANGELOG.md is skipped, and the allowlist works.
# 2. The real check: every pack in this repo against hq-core's default branch
#    (a blobless clone of the public repo). Set HQ_CORE_LIST=<file> to use a
#    saved file list instead of the network.
#
# Run locally: bash tests/core-script-references.test.sh
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHECK="$ROOT/scripts/check-core-script-refs.sh"
pass=0
failures=0
ok() { pass=$((pass + 1)); printf 'ok   %s\n' "$1"; }
bad() { failures=$((failures + 1)); printf 'FAIL %s\n' "$1" >&2; [ -n "${2:-}" ] && printf '     %s\n' "$2" >&2; return 0; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# --- 1. fixture behavior ----------------------------------------------------------
core="$tmp/core.txt"
printf '%s\n' core/scripts/hq-session.sh .claude/skills/deploy/scripts/guardrails-check.sh >"$core"

fixture() { # name -> fresh repo root with one pack
  local r="$tmp/$1"
  mkdir -p "$r/packages/hq-pack-x/scripts" "$r/packages/hq-pack-x/skills/x/scripts" "$r/tests"
  : >"$r/tests/core-script-references.allow"
  printf '%s' "$r"
}
expect() { # want-exit name root
  local want="$1" name="$2" r="$3" got=0
  out="$(bash "$CHECK" --core-list "$core" "$r" 2>&1)" || got=$?
  [ "$got" -eq "$want" ] && ok "$name" || bad "$name (exit $got, want $want)" "$out"
}

r="$(fixture present)"
printf 'bash "$HQ/core/scripts/hq-session.sh"\nbash .claude/skills/deploy/scripts/guardrails-check.sh\n' >"$r/packages/hq-pack-x/scripts/run.sh"
expect 0 "present core scripts pass" "$r"

r="$(fixture dangling)"
printf 'bash "$ROOT/.claude/skills/deploy/scripts/resolve-gone.sh" --x\n' >"$r/packages/hq-pack-x/scripts/run.sh"
expect 1 "a path to a core script hq-core does not ship fails" "$r"
case "$out" in *"packages/hq-pack-x/scripts/run.sh:1: .claude/skills/deploy/scripts/resolve-gone.sh"*) ok "the failure names file, line and path" ;; *) bad "the failure names file, line and path" "$out" ;; esac

r="$(fixture retired)"
printf 'const tools = ["guardrails-check.sh", "deploy-api-request.sh"];\n' >"$r/packages/hq-pack-x/scripts/launcher.ts"
expect 1 "a retired helper named without its folder fails" "$r"
case "$out" in *"deploy-api-request.sh was removed from hq-core"*) ok "the retired-name failure points at the supported path" ;; *) bad "the retired-name failure points at the supported path" "$out" ;; esac

r="$(fixture shipped)"
printf '#!/bin/sh\n' >"$r/packages/hq-pack-x/scripts/x-tool.sh"
printf '#!/bin/sh\n' >"$r/packages/hq-pack-x/skills/x/scripts/helper.sh"
printf 'bash core/scripts/x-tool.sh\nbash .claude/skills/x/scripts/helper.sh\n' >"$r/packages/hq-pack-x/skills/x/SKILL.md"
expect 0 "scripts that a pack in the repo installs pass" "$r"

r="$(fixture sentence)"
printf 'Run core/scripts/gone.sh.\nIt called deploy-api-request.sh.\n' >"$r/packages/hq-pack-x/README.md"
expect 1 "a path or retired name at the end of a sentence is still checked" "$r"
n_fail="$(printf '%s\n' "$out" | grep -c '^FAIL')"
[ "$n_fail" -eq 2 ] && ok "both sentence-final references are reported" || bad "both sentence-final references are reported" "$out"

r="$(fixture bounded)"
printf 'cat core/scripts/settings.json\nls repos/public/hq-core/scripts/gone.sh mycore/scripts/gone.sh\n' >"$r/packages/hq-pack-x/scripts/run.sh"
expect 0 "only whole core/scripts/... paths with a script extension count" "$r"

r="$(fixture changelog)"
printf -- '- Stopped calling .claude/skills/deploy/scripts/deploy-api-request.sh.\n' >"$r/packages/hq-pack-x/CHANGELOG.md"
expect 0 "CHANGELOG.md history is not checked" "$r"

r="$(fixture allowed)"
printf 'cat >"$T/core/scripts/legacy.sh"\n' >"$r/packages/hq-pack-x/scripts/t.test.sh"
expect 1 "an unlisted test plant fails" "$r"
printf '# planted on purpose\npackages/hq-pack-x/scripts/t.test.sh core/scripts/legacy.sh\n' >"$r/tests/core-script-references.allow"
expect 0 "an allowlisted reference passes" "$r"

# --- 2. this repo against hq-core ---------------------------------------------------
if [ -n "${HQ_CORE_LIST:-}" ]; then
  out="$(bash "$CHECK" --core-list "$HQ_CORE_LIST" "$ROOT" 2>&1)"; got=$?
else
  out="$(bash "$CHECK" "$ROOT" 2>&1)"; got=$?
fi
if [ "$got" -eq 0 ]; then
  ok "every pack's core script references exist in hq-core ($(printf '%s' "$out" | tail -1))"
else
  bad "every pack's core script references exist in hq-core (exit $got)" "$out"
fi

printf '\n%d passed, %d failed\n' "$pass" "$failures"
[ "$failures" -eq 0 ]
