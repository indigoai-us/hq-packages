#!/usr/bin/env bash
# Reads NAME=value lines on stdin and prints them back with the value replaced
# by <redacted> when the name contains a credential word anywhere in it. Lines
# without "=" pass through unchanged.
#
# claude-worker.sh pipes its boot-env diagnostic through this filter, and
# tests/redact-env-values.test.sh pins the behavior.
set -euo pipefail

awk '{
  i = index($0, "=")
  if (i > 0) {
    name = substr($0, 1, i - 1)
    if (toupper(name) ~ /(KEY|TOKEN|SECRET|PASSW|AUTH|CREDENTIAL|COOKIE|SIGNATURE|PRIVATE)/) {
      print name "=<redacted>"
      next
    }
  }
  print
}'
