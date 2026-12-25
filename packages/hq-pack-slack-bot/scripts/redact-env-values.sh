#!/usr/bin/env bash
# Reads NAME=value lines on stdin and prints them back with the value kept only
# for names on a short list of known-safe variables (and LC_* locale names).
# Every other value is replaced by <redacted>. Lines that are not NAME=value
# assignments are dropped, so a stray continuation line never prints.
#
# claude-worker.sh pipes its boot-env diagnostic through this filter, and
# tests/redact-env-values.test.sh pins the behavior.
set -euo pipefail

awk '
BEGIN {
  n = split("PATH HOME USER LOGNAME SHELL TMPDIR PWD SHLVL LANG TERM TERM_PROGRAM " \
            "TERM_PROGRAM_VERSION COLORTERM XPC_FLAGS XPC_SERVICE_NAME " \
            "SECURITYSESSIONID CLAUDECODE CLAUDE_CODE_ENTRYPOINT AWS_REGION " \
            "AWS_DEFAULT_REGION AWS_PROFILE ANTHROPIC_MODEL", names, " ")
  for (k = 1; k <= n; k++) safe[names[k]] = 1
}
{
  i = index($0, "=")
  if (i == 0) next
  name = substr($0, 1, i - 1)
  if (name !~ /^[A-Za-z_][A-Za-z0-9_]*$/) next
  if ((name in safe) || name ~ /^LC_[A-Z_]+$/) print
  else print name "=<redacted>"
}'
