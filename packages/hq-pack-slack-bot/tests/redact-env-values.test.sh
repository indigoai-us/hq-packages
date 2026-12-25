#!/usr/bin/env bash
# Pins the boot-env diagnostic filter used by claude-worker.sh: values are hidden
# for names that contain a credential word anywhere, and everything else is kept.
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
  "CLAUDE_CODE_OAUTH_TOKEN=$v" \
  "SSH_AUTH_SOCK=$v" \
  "aws_secret_lower=$v" \
  "AWS_REGION=us-east-1" \
  "PATH=/usr/bin:/bin" \
  "HOME=/Users/example" \
  "LANG=en_US.UTF-8" \
  "no equals sign here")"

output="$(printf '%s\n' "$input" | bash "$FILTER")"

fail=0
expect_line() {
  if ! printf '%s\n' "$output" | grep -qxF "$1"; then
    echo "FAIL: expected line: $1"
    fail=1
  fi
}

for name in AWS_SECRET_ACCESS_KEY AWS_ACCESS_KEY_ID AWS_SESSION_TOKEN \
  ANTHROPIC_API_KEY CLAUDE_CODE_OAUTH_TOKEN SSH_AUTH_SOCK aws_secret_lower; do
  expect_line "$name=<redacted>"
done
expect_line "AWS_REGION=us-east-1"
expect_line "PATH=/usr/bin:/bin"
expect_line "HOME=/Users/example"
expect_line "LANG=en_US.UTF-8"
expect_line "no equals sign here"

if printf '%s\n' "$output" | grep -qF "$v"; then
  echo "FAIL: a sample credential value survived redaction"
  fail=1
fi

# The worker must route its env dump through this filter.
if ! grep -qF 'redact-env-values.sh' "$WORKER"; then
  echo "FAIL: claude-worker.sh does not use redact-env-values.sh"
  fail=1
fi

[ "$fail" -eq 0 ] && echo "PASS: boot-env redaction"
exit "$fail"
