#!/usr/bin/env bash
# Self-test for the autonomous harness-evolver definition and policy template.
# Usage: selftest.sh [evolver-file] [policy-file]
# Defaults resolve relative to this script's lab location in the repo.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
evolver="${1:-$here/../../../agents/harness-evolver.md}"
policy="${2:-$here/../../../harness-templates/autonomy.yaml}"
fail=0
need() { # need <pattern> <label>
  if ! grep -qi "$1" "$evolver"; then
    echo "FAIL missing $2: $1"
    fail=1
  fi
}
absent() {
  if grep -qi "$1" "$evolver"; then
    echo "FAIL must be absent $2: $1"
    fail=1
  fi
}

# Autonomy machinery present, with the conservative defaults.
need "Phase 0 - Autonomous trigger evaluation" "phase 0"
need "CANDIDATE_MARKER_autonomous_evolver_2" "revision marker"
need "autonomy_disabled_by_tray" "tray switch handling"
need "POST /harness-autonomy" "tray listener endpoint"
need "T3/T4/T5/T6" "cooldown trigger classes (T6 classified)"
need "BASELINE_DUE" "decision enum"
need "EVOLVE_DUE" "decision enum"
need "AUDIT_PENDING" "decision enum"
need "COOLDOWN" "decision enum"
need "ESCALATE" "decision enum"
need "concurrent_session" "lock handling"
need "insufficient evidence" "no-guess rule"
need "max_autonomous_iterations_per_run: 1" "one-iteration budget"
need "cooldown_hours_after_iteration" "cooldown"
need "regression.delta_points" "regression threshold"
need "same_class_count" "repeated-failure threshold"
need "autonomy-state.yaml" "runtime state"
need "explicit user confirmation" "live-promotion ceiling"

# Pre-existing safety rules must survive (no weakening).
need "Model fixed" "invariant 1"
need "No benchmark gaming" "invariant 2"
need "No application cheating" "invariant 3"
need "No live mutation" "invariant 4"
need "No remote side effects" "invariant 6"
need "harness-auditor" "auditor gate"
need "load-proof" "load proof"

# Old manual-only repeat rule must be gone.
absent "Continue only if the user asks" "manual-only repeat rule"

# Policy template carries the same defaults the agent quotes.
for key in "max_autonomous_iterations_per_run: 1" "cooldown_hours_after_iteration: 24" "delta_points: 0.10" "same_class_count: 3" "max_baseline_age_days: 30" "ceiling: candidate-audit"; do
  if ! grep -q "$key" "$policy"; then
    echo "FAIL policy missing: $key"
    fail=1
  fi
done
perl -MYAML -e 'YAML::LoadFile($ARGV[0]) or die "yaml parse failed\n"' "$policy"

if [ "$fail" -eq 0 ]; then
  echo "autonomy-selftest: PASS"
fi
exit "$fail"
