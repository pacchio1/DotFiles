# Spec: autonomous harness-evolver (trigger-based evolution)

Status: implemented as global-lab candidate revision 2, pending re-audit.
Date: 2026-12-14, revised 2026-12-15 (tray toggle, branch `harness-autonomy-tray`).
Scope: the Meta-Harness agent definition, its policy/state templates, and the
opencode-tray on/off switch. No benchmark task, check, or score is changed.

## /goal

`harness-evolver` autonomously decides, at the start of every session and from
recorded evidence only, whether to do nothing, re-baseline, run one evolution
iteration up to candidate+audit, or escalate to the user — without being told
`evolve` and without ever promoting to the live configuration on its own.

DONE WHEN:

- [ ] Every evolver session starts with a Phase 0 trigger evaluation; the
      decision and its evidence are recorded before any other action.
- [ ] The decision is one of `NOOP`, `BASELINE_DUE`, `EVOLVE_DUE`,
      `AUDIT_PENDING`, `COOLDOWN`, `ESCALATE`, produced by the priority table
      in the agent definition from the thresholds in the policy template.
- [ ] Conservative evidence triggers only: subject/config/benchmark drift,
      missing official baseline, measured regression on the official
      (3-repeat) basis, the same failure class repeated >= threshold, stale
      baseline with harness changes since, pending audit, broken load-proof.
      No trigger fires on a single run, a hunch, or token/time pressure.
- [ ] Autonomy ceiling: baseline/diagnosis/candidate/audit and a `best/`
      snapshot may complete without asking. Applying anything to the live
      tracked config always requires explicit user confirmation.
- [ ] Budget: max 1 autonomous iteration per run, then cooldown
      (`cooldown_until` in runtime state) blocks a new autonomous iteration;
      the lab lock is still mandatory. Explicit user commands override the
      trigger decision for that session (recorded as an override) but never
      the invariants, the lock, or the auditor gate.
- [ ] All seven existing hard invariants survive verbatim in substance; the
      old "continue only if the user asks" repeat rule is replaced by the
      trigger/cooldown rules above.
- [ ] Policy defaults live in a versioned template
      (`.config/opencode/harness-templates/autonomy.yaml`); mutable runtimes
      state lives only in `~/.local/share/opencode/harness/autonomy-state.yaml`
      (never versioned in DotFiles).
- [ ] `check` evaluates and records only; `autonomous` evaluates and acts
      within the ceiling; `status` reports trigger state, last decision and
      cooldown.
- [ ] The candidate is proven loaded (`opencode debug agents` in a temp
      project + runtime canary) and approved by `harness-auditor` before it
      is applied to the live agent file.

INVARIANTS:

- Model/provider/variant fixed per experiment, exactly as before.
- No benchmark or test weakening; v2 frozen, v3 rev 3 untouched by this change.
- No live mutation during experiments; candidates stay isolated until the
  separate, confirmed promotion step.
- No `git push`, no secrets, no dependency installs, no destructive commands
  without approval.
- A running session never reloads its own agent: any change to the evolver
  itself takes effect only in fresh sessions.

ESCALATE WHEN:

- Trigger evidence is missing, contradictory, or unverifiable (decision must
  be `ESCALATE` or `NOOP` with `insufficient_evidence`, never a guessed
  `EVOLVE_DUE`).
- The policy/state file is malformed or the lock is held by another session.
- Acting would require touching the model, the benchmark, application code,
  secrets, or the live config.

CONTEXT (verified facts, 2026-12-14):

- Current agent: `.config/opencode/agents/harness-evolver.md`, 224 lines,
  SHA-256 `bfd55184…e708504acde9a0`; manual commands only; Phase H reads
  "Continue only if the user asks"; default limit 3 iterations per session.
- Project lab v3 rev 3 is auditor-approved; no official baseline exists yet
  (`impact.yaml` inputs are null; `runs/baseline-3052fe12-20261214` is a
  partial pilot, repeats=1, Dogma-only).
- Live drift exists today: `subjects/agentic-coding-dogma/resolved.json`
  registers the previous Dogma system prompt, while the tracked
  `agentic-coding-dogma.md` has uncommitted user edits. Under the new rules
  this is a T0 drift trigger (re-capture subjects before any baseline);
  this change does not touch that file.
- Runtime harness state is at `~/.local/share/opencode/harness/` (registry,
  global-lab, knowledge, locks, sessions); templates are versioned in
  `.config/opencode/harness-templates/`.
- Verification tooling: `perl -MYAML` parses YAML; PyYAML is not installed.
  `opencode debug agents` (2.5.1) resolves the evolver system prompt, which
  makes load-proof assertions possible.
- An OpenCode agent is prompt+permissions executed inside a session: it is
  not a resident daemon. "Autonomous" therefore means self-triggering
  evaluation at session start plus the explicit `autonomous` command;
  periodic headless invocation remains an external scheduling choice and is
  out of scope here.

OUTPUT:

- Candidate package in the global lab
  (`candidates/autonomous-evolver-<shortsha>/`): modified
  `harness-evolver.md`, the two autonomy templates, `manifest.yaml`,
  `diff.patch`, `notes.md`, load-proof and canary evidence.
- On auditor approval: live agent + templates updated, runtime policy/state
  bootstrapped, global-lab `best/` snapshot + `history/` entry + registry
  update, lab README and a `checks/autonomy/selftest.sh` added.
- Final report: trigger table, thresholds, what the first real evaluation
  would decide today, verification results, residual limits.

BUDGET: one implementation pass plus at most two audit-fix rounds. If the
auditor does not approve within that budget, deliver the candidate and the
unresolved gaps instead of forcing promotion.

## Trigger table (normative summary; the agent file is authoritative)

Priority order; first match wins. Thresholds are policy values with the
defaults shown.

| # | Trigger | Evidence required | Decision |
| --- | --- | --- | --- |
| T0 | Integrity drift | Any hash mismatch vs the last official baseline manifest or `subjects/` registration: subject resolved config, benchmark lock, model pin, OpenCode version | `BASELINE_DUE` (re-capture + canary first) |
| T1 | No official baseline | Registry/lab has no official (3-repeat) baseline; pilots/canaries do not count | `BASELINE_DUE` |
| T2 | Audit pending | Candidate exists, no verdict recorded, not rejected | `AUDIT_PENDING` (send to auditor, then stop) |
| T3 | Measured regression | Official suite/impact median (3 repeats) drops >= `regression.delta_points` (default 0.10) vs recorded best/baseline | `EVOLVE_DUE` |
| T4 | Repeated failure class | Same Phase-C failure class >= `repeated_failure.same_class_count` (default 3) in the latest official baseline/dev evidence, no candidate addressing it | `EVOLVE_DUE` |
| T5 | Broken proof mechanics | Latest load-proof/canary for the current harness missing or failed | `EVOLVE_DUE` (scoped to proof mechanics) unless T0/T1 already fired |
| T6 | Stale baseline | Baseline older than `staleness.max_baseline_age_days` (default 30) **and** harness files changed since | `BASELINE_DUE` |
| T7 | Environment errors | Latest runs mostly `invalid` for environment reasons | `ESCALATE` (fix the environment, do not evolve the harness) |

Rules wrapped around the table:

- `COOLDOWN` pre-empts T3/T4/T5 (soft triggers) while
  `now < cooldown_until`; T0/T1/T2/T7 are integrity/safety and still surface
  (T0/T1 read-only re-capture planning, T2 audit dispatch, T7 escalation),
  but no new candidate starts during cooldown.
- Order of evaluation is lock check -> cooldown flag -> T0..T7. The lock is
  acquired before any baseline/candidate mutation; a held lock yields
  `NOOP` with reason `concurrent_session`.
- Missing or unverifiable evidence for a trigger = that trigger does not
  fire. If nothing fires: `NOOP` with the reasons listed.
- Explicit user commands (`baseline`, `evolve`, `evolve 3`) override the
  decision for the session; the evaluation is still recorded with
  `override: true`. `status`/`report` never get hijacked into an iteration.
- After an autonomous baseline or iteration completes, set
  `cooldown_until = now + cooldown_hours_after_iteration` (default 24h) and
  the next decision prices that in.

## Tray toggle (revision 2)

The switch is the `enabled:` key of `~/.local/share/opencode/harness/autonomy.yaml`
(default `true` when the file or key is absent). Writers: the GNOME tray menu
switch "Auto-evolve harness" (`extension.js`, logic in pure `lib/core.js`) and
`POST /harness-autonomy {"enabled": bool}` on the tray listener (localhost
only; `GET` returns the current value) — the latter is the channel for tray
apps that cannot write the file directly, e.g. the Windows tray. Reader:
harness-evolver Phase 0, before any trigger: `false` -> `NOOP` with reason
`autonomy_disabled_by_tray` (recorded; explicit chat commands still override),
`true` -> evaluate T0-T7 and auto-evolve within the ceiling. Cooldown classes
are now explicit: T3/T4/T5/T6 are soft (`COOLDOWN` defers them); T0/T1 stay
`BASELINE_DUE` with cheap prerequisites only during cooldown, T2 still
dispatches audit, T7 still escalates.

Verified by: `node --test` on the pure toggle functions (6 tests),
`python3 -m unittest` on the listener functions + HTTP endpoint (7 tests),
and the lab `checks/autonomy/selftest.sh` (explicit-args and no-args).

## Known first evaluation (illustration, not a run)

For the DotFiles project lab today: T0 fires (Dogma subject drift) and T1
fires (no official v3 baseline). Correct autonomous behaviour at the next
evolver session would be: record `BASELINE_DUE` with both triggers, do not
start an evolution candidate, and surface that subject re-capture is a
prerequisite — exactly the behaviour this spec adds.
