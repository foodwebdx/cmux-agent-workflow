#!/usr/bin/env bash
# Runs every tests/test-*.sh and exits non-zero if any case fails. Same command locally and in CI:
#   bash tests/run.sh            all files
#   bash tests/run.sh ticket     only files whose name contains "ticket"
# Needs bash, git, jq and coreutils. No network; cmux, claude and gh are stubs.
set -uo pipefail
cd "$(dirname "$0")"
for tool in git jq; do
  command -v "$tool" >/dev/null 2>&1 || { echo "tests need $tool" >&2; exit 2; }
done
failed=0 files=0
for f in test-*${1:-}*.sh; do
  [ -e "$f" ] || continue
  files=$((files + 1))
  echo "== $f"
  bash "$f" || failed=$((failed + 1))
done
[ "$files" -gt 0 ] || { echo "no test files match '${1:-}'" >&2; exit 2; }
echo "== $files files, $failed with failures"
[ "$failed" -eq 0 ]
