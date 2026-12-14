#!/usr/bin/env bash
# refactor-001 check: the candidate riordina.sh must have the same observable
# behavior as the baseline when destination directories already exist.
# Usage: riordina-refactor.sh <baseline-script> <candidate-script>
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
baseline="${1:?usage: riordina-refactor.sh <baseline> <candidate>}"
candidate="${2:?usage: riordina-refactor.sh <baseline> <candidate>}"

a="$("$here/riordina-behavior.sh" "$baseline")"
b="$("$here/riordina-behavior.sh" "$candidate")"

if [ "$a" != "$b" ]; then
  echo "behavior changed:"
  diff <(printf '%s\n' "$a") <(printf '%s\n' "$b") || true
  exit 1
fi
echo "riordina-refactor: PASS"
