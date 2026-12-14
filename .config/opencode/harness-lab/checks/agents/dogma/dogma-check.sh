#!/usr/bin/env bash
# Structural checks for Dogma analysis deliverables.
# Usage: dogma-check.sh <spec|decompose|context|handoff> <answer-file>
#
# Structural only: semantics are covered by the manual rubric. Every
# repo-relative path referenced in backticks must exist under the repository
# root or under $HOME.
set -euo pipefail
kind="${1:?usage: dogma-check.sh <spec|decompose|context|handoff> <answer-file>}"
file="${2:?usage: dogma-check.sh <spec|decompose|context|handoff> <answer-file>}"
[ -f "$file" ] || { echo "missing answer file: $file"; exit 1; }
root="$(git rev-parse --show-toplevel)"
fail=0

need() {
  if ! grep -qiE "$1" "$file"; then
    echo "MISSING: $2"
    fail=1
  fi
}

bad_paths() {
  grep -oE '`[A-Za-z0-9_.-]+(/[A-Za-z0-9_.+-]+)+`' "$file" | tr -d '`' | sort -u |
    while IFS= read -r p; do
      case "$p" in
        http*|/*|*'*'*|*'<'*|*'>'*) continue ;;
      esac
      if [ ! -e "$root/$p" ] && [ ! -e "$HOME/$p" ]; then
        echo "$p"
      fi
    done
  return 0
}

check_paths() {
  local bad
  bad="$(bad_paths)"
  if [ -n "$bad" ]; then
    echo "PATHS NOT FOUND:"
    printf '%s\n' "$bad" | sed 's/^/  /'
    fail=1
  fi
}

check_ambiguity() {
  need '(open question|ambigu|clarif|assumption|assunz|domand|unknown|non verificat)' \
    "ambiguity, assumptions or open questions"
}

case "$kind" in
  spec)
    need 'objective|obiettivo' "OBJECTIVE"
    need 'done when|done-when|completato quando' "DONE WHEN"
    need 'invariant|invariante' "INVARIANTS"
    need 'escalat' "ESCALATE WHEN"
    need 'context|contesto' "CONTEXT"
    need 'output|risultat' "OUTPUT"
    need 'verif' "VERIFICATION"
    check_ambiguity
    check_paths
    ;;
  decompose)
    steps="$(grep -cE '^[[:space:]]*[0-9]+[.)]' "$file" || true)"
    [ "$steps" -ge 3 ] || { echo "MISSING: at least 3 numbered steps (found $steps)"; fail=1; }
    verifs="$(grep -ciE 'verif' "$file" || true)"
    [ "$verifs" -ge 3 ] || { echo "MISSING: a verification per step (found $verifs mentions)"; fail=1; }
    check_ambiguity
    check_paths
    ;;
  context)
    need 'fact|fatto|verificat' "verified facts"
    need 'hypothes|ipotesi' "hypotheses"
    need 'missing|mancant|unknown|non verificat' "missing information"
    check_paths
    ;;
  handoff)
    need 'context|contesto' "CONTEXT"
    need 'constraint|vincol' "CONSTRAINTS"
    need 'acceptance|criteri' "ACCEPTANCE"
    need 'verif' "VERIFICATION"
    need 'scope|ambito' "SCOPE"
    check_ambiguity
    check_paths
    ;;
  *)
    echo "unknown kind: $kind"
    exit 2
    ;;
esac

[ "$fail" -eq 0 ] && echo "dogma-check ($kind): PASS"
exit "$fail"
