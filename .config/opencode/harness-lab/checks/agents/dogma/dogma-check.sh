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
  grep -oE '`[^`]+`' "$file" | tr -d '`' | sort -u |
    while IFS= read -r raw; do
      p="$raw"
      case "$p" in
        *" "*|http*|*'://'*|*'*'*|*'<'*|*'>'*) continue ;;
      esac
      # Normalize line/column suffixes and trailing slashes before testing.
      p="${p%%:[0-9]*}"
      p="${p%%#L[0-9]*}"
      while [ "${p%/}" != "$p" ]; do p="${p%/}"; done
      [ -n "$p" ] || continue
      # Expand a leading ~ so it is checked against the real home.
      case "$p" in
        "~/"*) p="$HOME/${p:2}" ;;
        "~") p="$HOME" ;;
      esac
      # Deliverable placeholders produced by the runner are not repository paths.
      case "$p" in
        answer.md|handoff.md) continue ;;
      esac
      # Absolute paths (including the expanded ~) are checked directly.
      case "$p" in
        /*) [ -e "$p" ] || echo "$raw"; continue ;;
      esac
      # Relative token: path-like only if @-scoped, with a known extension, or
      # starting from an existing top-level entry. This skips model ids such as
      # provider/model and generic prose.
      pathlike=0
      case "$p" in
        *@*|*.md|*.sh|*.js|*.mjs|*.ts|*.py|*.json|*.jsonc|*.yaml|*.yml|*.cs|*.php|*.css|*.html) pathlike=1 ;;
      esac
      first="${p%%/*}"
      if [ "$first" != "$p" ] && [ -e "$root/$first" ]; then pathlike=1; fi
      [ "$pathlike" -eq 1 ] || continue
      [ -e "$root/$p" ] || echo "$raw"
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
