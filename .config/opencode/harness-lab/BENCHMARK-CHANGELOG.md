# Benchmark changelog

Every benchmark change needs an entry here, new hashes in `benchmark.lock` and
`harness-auditor` approval before use.

## v3 - 2026-12-14 - multi-agent extension

Status: **pending harness-auditor approval** (`tasks.yaml` has `status: pending-audit`).

Reason: track two distinct subjects with different responsibilities instead of a
single agent score.

Preserved:

- v2 catalog is byte-identical in `benchmarks/tasks.v2.yaml`
  (SHA-256 `13a7f74b40f219ac2b35c1c873b5f433275b56b8f71fc7e17a2b32afba3b5772`).
- v2 checks are unchanged; their hashes are in `benchmarks/v2.lock`.
- The existing pilot run `runs/baseline-3052fe12-20261214/` is untouched and is
  **not** an official baseline.

Added:

- `subjects`: `build` (weight 0.9, implementation suite) and
  `agentic-coding-dogma` (weight 0.1, analysis and handoff suite).
- Four Dogma tasks: `dogma-spec-001`, `dogma-decompose-001`,
  `dogma-context-001`, `dogma-handoff-001`, with ambiguity handling as an
  explicit dimension.
- Workflow task `workflow-handoff-001` (Dogma to Build), excluded from impact.
- `impact.yaml`: `impact = 0.9 * norm(build) + 0.1 * norm(dogma)`, null when a
  suite is missing, never a direct agent comparison.
- `subjects/` registrations: resolved agent definitions, global config sources
  and hashes. Build's built-in system prompt is registered as inaccessible.
- `checks/agents/dogma/dogma-check.sh` (structural: spec, decompose, context,
  handoff) and `checks/workflow/handoff-build.sh` (handoff valid and Build
  worktree passes the deterministic check).
- Runtime canaries for both subjects with temporary database, fixed model and
  exported session agent identity (2026-12-14).

Changed:

- `tasks.yaml` is now v3. It references the frozen v2 catalog for existing task
  definitions and adds the new ones. No v2 task or check was edited.

Hashes (`benchmark.lock`):

| Asset | SHA-256 |
| --- | --- |
| `tasks.yaml` (v3) | `efdd9358e5e9d610ed879933f9bbe387e6a99681664f6f286549402165ce0c40` |
| `benchmarks/tasks.v2.yaml` | `13a7f74b40f219ac2b35c1c873b5f433275b56b8f71fc7e17a2b32afba3b5772` |
| `impact.yaml` | `6449c8c6961089fc9487cd422b15eebac163980c7c133e7c1cdc36fa428bfc21` |
| `checks/agents/dogma/dogma-check.sh` | `76e58feb65da989b590b3ae1a18b77b442837c674839cd1fe56b46779193a78c` |
| `checks/workflow/handoff-build.sh` | `d3e7ef10c28d6bafe95cf8b99d589e2d3b3f3614f4f08614e5eb8131b01de63a` |
| `subjects/build/resolved.json` | `fefdd239a49c4ae1c3e954ed0bc0626e7c8425e572e96abd61f96e2c3c1811a3` |
| `subjects/agentic-coding-dogma/resolved.json` | `51995f1bb4b2e38ae5bfc488fb7efa6af0297adec5d1a3c5ebd39b3cec87a415` |
| `subjects/global-config.json` | `3122835490d78f1e825826359cce398d6801844621f8aefea913da2ea20e0e77` |

Impact on existing results: none of the recorded v2 results are rescored or
compared with v3. The v2 pilot remains excluded from aggregates.

Rollback: restore `tasks.yaml` from `benchmarks/tasks.v2.yaml` and remove the
v3-only files. The v2 catalog and checks were never modified.
