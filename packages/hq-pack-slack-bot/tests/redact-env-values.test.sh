#!/usr/bin/env bash
# Pins the boot-env diagnostic filter used by claude-worker.sh: values are kept
# only for known-safe names (and LC_* locale names), every other value is hidden,
# and lines that are not NAME=value assignments are dropped.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
FILTER="$HERE/../scripts/redact-env-values.sh"
WORKER="$HERE/../scripts/claude-worker.sh"
[ -f "$FILTER" ] || { echo "FAIL: missing $FILTER"; exit 1; }

# Sample values are built from pieces so no secret-shaped literal sits in the repo.
v="sample$((40 + 2))value"

input="$(printf '%s\n' \
  "AWS_SECRET_ACCESS_KEY=$v" \
  "AWS_ACCESS_KEY_ID=$v" \
  "AWS_SESSION_TOKEN=$v" \
  "ANTHROPIC_API_KEY=$v" \
  "ANTHROPIC_CUSTOM_HEADERS=X-Example: $v" \
  "ANTHROPIC_BASE_URL=https://user:$v@example.invalid" \
  "CLAUDE_CODE_OAUTH_TOKEN=$v" \
  "SSH_AUTH_SOCK=$v" \
  "SOMETHING_NEW=$v" \
  "AWS_REGION=us-east-1" \
  "PATH=/usr/bin:/bin" \
  "HOME=/Users/example" \
  "LANG=en_US.UTF-8" \
  "LC_ALL=en_US.UTF-8" \
  "continuation line $v" \
  "not a name=$v")"

output="$(printf '%s\n' "$input" | bash "$FILTER")"

fail=0
expect_line() {
  if ! printf '%s\n' "$output" | grep -qxF "$1"; then
    echo "FAIL: expected line: $1"
    fail=1
  fi
}

for name in AWS_SECRET_ACCESS_KEY AWS_ACCESS_KEY_ID AWS_SESSION_TOKEN \
  ANTHROPIC_API_KEY ANTHROPIC_CUSTOM_HEADERS ANTHROPIC_BASE_URL \
  CLAUDE_CODE_OAUTH_TOKEN SSH_AUTH_SOCK SOMETHING_NEW; do
  expect_line "$name=<redacted>"
done
expect_line "AWS_REGION=us-east-1"
expect_line "PATH=/usr/bin:/bin"
expect_line "HOME=/Users/example"
expect_line "LANG=en_US.UTF-8"
expect_line "LC_ALL=en_US.UTF-8"

if printf '%s\n' "$output" | grep -qF "$v"; then
  echo "FAIL: a sample value survived redaction"
  fail=1
fi
if [ "$(printf '%s\n' "$output" | wc -l | tr -d ' ')" -ne 14 ]; then
  echo "FAIL: expected 14 output lines (non-assignment lines dropped)"
  fail=1
fi

# The worker must pipe its env dump through this filter (a code line, not a
# comment), and must list names with compgen rather than splitting env output.
if ! grep -E '^[^#]*\| if \[\[ -f "\$REDACT_ENV" \]\]; then bash "\$REDACT_ENV"' "$WORKER" >/dev/null; then
  echo "FAIL: claude-worker.sh does not pipe the env dump through redact-env-values.sh"
  fail=1
fi
if grep -E '^[^#]*env \| awk -F=' "$WORKER" >/dev/null; then
  echo "FAIL: claude-worker.sh still lists names by splitting env output"
  fail=1
fi

[ "$fail" -eq 0 ] && echo "PASS: boot-env filter"
exit "$fail"
