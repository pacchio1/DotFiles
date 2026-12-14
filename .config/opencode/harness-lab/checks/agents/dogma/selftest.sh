#!/usr/bin/env bash
# Self-test for dogma-check.sh path normalization. Writes only to a temp dir.
# Every case must produce the documented exit status.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
check="$here/dogma-check.sh"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT

cat > "$T/template.md" <<'EOF'
OBJECTIVE: exercise path normalization
DONE WHEN: all cases pass
INVARIANTS: the check is deterministic
ESCALATE WHEN: a case is ambiguous
CONTEXT: `@TOKEN@`
OUTPUT: a verdict
VERIFICATION: bash dogma-check.sh spec case.md
OPEN QUESTIONS: none. ASSUMPTION: none.
EOF

fail=0
run_case() {
  local token="$1" expect="$2" got
  sed "s|@TOKEN@|$token|" "$T/template.md" > "$T/case.md"
  set +e
  bash "$check" spec "$T/case.md" >/dev/null 2>&1
  got=$?
  set -e
  if [ "$expect" = pass ] && [ "$got" -ne 0 ]; then
    echo "FAIL expected pass: $token (exit $got)"
    fail=1
  elif [ "$expect" = fail ] && [ "$got" -eq 0 ]; then
    echo "FAIL expected fail: $token"
    fail=1
  fi
}

run_case 'scripts/riordina.sh' pass
run_case '~/.config/opencode' pass
run_case 'scripts/riordina.sh:42' pass
run_case 'agents/' pass
run_case 'file:///tmp/x' pass
run_case 'opencode/subq-savant-1.4-free' pass
run_case 'answer.md' pass
run_case 'does-not-exist@local/nope.js' fail
run_case 'does-not-exist.md' fail
run_case 'does-not-exist/thing.sh' fail

if [ "$fail" -eq 0 ]; then
  echo "dogma-selftest: PASS (10 cases)"
fi
exit "$fail"
