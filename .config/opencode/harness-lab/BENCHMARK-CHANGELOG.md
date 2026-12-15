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

## v3 revision 2 - 2026-12-14 - post-audit fixes

Status: **pending re-audit**. Trigger: the first `harness-auditor` review returned
`CHANGES REQUIRED` with two concrete gaps.

Fixed:

1. `dogma-check.sh` path extraction now checks `@`-scoped paths and bare
   filenames with known extensions, not only slash paths. Runner deliverables
   (`answer.md`, `handoff.md`) are explicitly skipped. Negative fixtures verified:
   `does-not-exist@local/nope.js` and `does-not-exist.md` fail; a valid path and a
   deliverable placeholder pass.
2. Canary provenance is retained in `runs/canary-*-20261214-r2/`: exact prompt,
   `debug-paths.txt` with the temporary database path, raw `session export`,
   the extraction command and its output, and SHA-256 of every evidence file.
   The earlier summary-only canary runs are marked `superseded_by`.
3. `harness-templates/registry.yaml` no longer contains a machine-specific
   commented path.

New hashes (see `benchmark.lock` for the full list):

| Asset | SHA-256 |
| --- | --- |
| `tasks.yaml` (v3 rev 2) | `94badffe2a38cb714b54bc44c43c7b3288cccd04101748b3d2a46840db4976ac` |
| `checks/agents/dogma/dogma-check.sh` | `403babfaebb0ed9d0af5c11b52c85c77f3e86879404f301aeb823c18e6cf995b` |

Unchanged: v2 catalog and v2 checks, impact formula and weights, subject registrations.

## v3 revision 3 - 2026-12-14 - path normalization

Status: **pending re-audit**. Trigger: the second `harness-auditor` review found
that revision 2's path extraction was over-broad and could false-fail valid
references.

Fixed:

- Normalize before the existence test: expand a leading `~`, strip `:line` and
  `#Lline`, strip trailing slashes, skip URIs with a scheme.
- Only test relative tokens that are path-like: @-scoped, with a known file
  extension, or starting from an existing top-level entry. Model ids such as
  `opencode/subq-savant-1.4-free` and generic references are no longer flagged.
- Added `checks/agents/dogma/selftest.sh`: 10 cases, 7 expected pass
  (`scripts/riordina.sh`, `~/.config/opencode`, `scripts/riordina.sh:42`,
  `agents/`, `file:///tmp/x`, a model id, `answer.md`) and 3 expected fail
  (`does-not-exist@local/nope.js`, `does-not-exist.md`,
  `does-not-exist/thing.sh`). Result: `dogma-selftest: PASS (10 cases)`.
- Canary manifests clarify that no `#variant` was requested while the session
  records the provider default (`default`).

New hashes (see `benchmark.lock` for the full list):

| Asset | SHA-256 |
| --- | --- |
| `tasks.yaml` (v3 rev 3) | `4c889671af944e3b25dd578bb552b09b67ffd9099e87174da38c40109b2031ee` |
| `checks/agents/dogma/dogma-check.sh` | `5da0b6c1e664f3072f2d294299adcdbd55975a9aec6a7032d5d454bf3e0b23a3` |
| `checks/agents/dogma/selftest.sh` | `06023b92b1bfe3c2e5fffc56dd476008801d2bea0a2adceb0d3d4d6617a90d19` |

Unchanged: v2 catalog and v2 checks, impact formula and weights, subject registrations, canary evidence.

### Audit result

- 2026-12-14, `harness-auditor`: **APPROVED** for v3 revision 3.
- Earlier rounds: revision 1 -> CHANGES REQUIRED (canary provenance, path extraction);
  revision 2 -> CHANGES REQUIRED (over-broad path extraction); revision 3 -> APPROVED.
- The `status: pending-audit` field inside `tasks.yaml` belongs to the approved artifact and is
  intentionally not edited after approval. This changelog entry is the approval record.
- v3 revision 3 may proceed to the official baseline, which has not been started.

## v3 revision 4 - 2026-12-15 - subject re-capture before official baseline

Status: **pending re-audit**. Trigger: `subjects/README.md` requires re-capture
before any official baseline; drift check found exactly two changed global
files since the revision-3 capture.

Recaptured (2026-12-15T19:16+01:00, OpenCode 2.5.1, `opencode debug agents`):

- `subjects/build/resolved.json`: unchanged except `captured_at` (drift: none).
- `subjects/agentic-coding-dogma/resolved.json`: system prompt changed
  (length 2886 -> 4315, SHA-256 `8e2f7d09…`) following the user's rewrite of
  `agentic-coding-dogma.md` into a prompt-only agent (uncommitted on branch
  `harness-autonomy-tray`, excluded from feature commits, registered here as
  the live subject definition).
- `subjects/global-config.json`: hashes recomputed for the same 18 files;
  changed: `agentic-coding-dogma.md` (above) and `harness-evolver.md`
  (autonomous Phase 0 promotion, auditor APPROVED 2026-12-15). Providers,
  MCP servers and config sources unchanged.

New hashes (see `benchmark.lock`):

| Asset | SHA-256 |
| --- | --- |
| `tasks.yaml` (v3 rev 4) | `378aff16df735146f82490f47c1972889e75a451bd120b2e7375620c2625a6e3` |
| `subjects/build/resolved.json` | `e49ff1a9d68d21ff992cfb037617f4bf68d8dcea5e93a669215043569123e4c6` |
| `subjects/agentic-coding-dogma/resolved.json` | `5aa1aaf9de5b161ea15930eaf2045e4d52a1c1c02cd9a60c1109450b69cf9756` |
| `subjects/global-config.json` | `8b102ce57325e3cca17261ed9a897c5c0a355a4f69ab8b46482165f39c3e358b` |

Unchanged: v2 catalog and v2 checks, all v3 tasks/checks, impact formula.
No official baseline has run yet; revision 4 awaits auditor approval first.

### Audit result (revision 4)

- 2026-12-15, `harness-auditor`: **APPROVED** for v3 revision 4 (subject
  re-capture; tasks/checks/impact unchanged, both locks verify, no secrets).
- The `status: pending-audit` field inside `tasks.yaml` belongs to the
  approved artifact and is intentionally not edited after approval.
- The official v3 baseline may now run (Build -> Dogma -> workflow).
