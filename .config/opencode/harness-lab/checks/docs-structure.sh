#!/usr/bin/env bash
# docs-001 structural check: every script in scripts/ is documented by name,
# and every scripts/<name> mentioned in the README exists.
set -euo pipefail
root="$(git rev-parse --show-toplevel)"
readme="$root/scripts/Readme.md"
fail=0

for f in "$root"/scripts/*; do
  [ -f "$f" ] || continue
  name="$(basename "$f")"
  [ "$name" = "Readme.md" ] && continue
  if ! grep -qF "$name" "$readme"; then
    echo "NOT DOCUMENTED: $name"
    fail=1
  fi
done

while IFS= read -r p; do
  [ -e "$root/$p" ] || { echo "DOCUMENTED BUT MISSING: $p"; fail=1; }
done < <(grep -oE 'scripts/[A-Za-z0-9_.+-]+' "$readme" | sort -u)

[ "$fail" -eq 0 ] && echo "docs-structure: PASS"
exit "$fail"
