#!/usr/bin/env bash
# workflow-handoff-001 check: a Dogma handoff must be structurally valid and
# the Build worktree that executed it must pass the deterministic task check.
# Usage: handoff-build.sh <handoff-file> <worktree>
set -euo pipefail
handoff="${1:?usage: handoff-build.sh <handoff-file> <worktree>}"
worktree="${2:?usage: handoff-build.sh <handoff-file> <worktree>}"
here="$(cd "$(dirname "$0")" && pwd)"

git -C "$worktree" rev-parse --show-toplevel >/dev/null
bash "$here/../agents/dogma/dogma-check.sh" handoff "$handoff"
bash "$here/../riordina-bug.sh" "$worktree/scripts/riordina.sh"

echo "workflow-handoff: PASS"
