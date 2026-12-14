#!/usr/bin/env bash
# Repo-wide syntax gate. Read-only, no artifacts left behind.
set -euo pipefail
root="$(git rev-parse --show-toplevel)"
cd "$root"
fail=0

while IFS= read -r f; do
  bash -n "$f" || { echo "bash syntax FAIL: $f"; fail=1; }
done < <(git ls-files '*.sh')

while IFS= read -r f; do
  node --check "$f" >/dev/null 2>&1 || { echo "node syntax FAIL: $f"; fail=1; }
done < <(git ls-files '*.js')

while IFS= read -r f; do
  python3 -c 'import sys; p=sys.argv[1]; compile(open(p, encoding="utf-8").read(), p, "exec")' "$f" \
    || { echo "python syntax FAIL: $f"; fail=1; }
done < <(git ls-files '*.py')

[ "$fail" -eq 0 ] && echo "syntax-all: PASS"
exit "$fail"
