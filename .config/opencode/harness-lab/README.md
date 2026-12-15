# Harness Lab

Persistent workspace for the `harness-evolver` Meta-Harness optimization loop.

The principle: **keep the model fixed, evolve the harness**. A candidate is promoted only when it is measurably better, reproducible on a validation split, audited by `harness-auditor`, and free of regressions.

## Layout

| Path | Purpose |
| --- | --- |
| `README.md` | This document: lifecycle, contracts, commands |
| `PROJECT.md` | Project profile: stack, architecture, tools, validated checks, limits |
| `CONFIG-SOURCES.md` | Which global config each lab loads, and how to isolate it |
| `tasks.yaml` | Benchmark v3 (multi-agent), layered over the frozen v2 catalog |
| `benchmarks/` | Frozen v2 catalog and lock, plus version rules |
| `subjects/` | Resolved configurations of Build and Dogma, and global config registration |
| `impact.yaml` | Operational impact aggregate template (90/10), filled only after official baselines |
| `BENCHMARK-CHANGELOG.md` | Every benchmark change, with hashes and audit status |
| `checks/` | Deterministic benchmark checks (frozen assets, run from a pristine baseline copy) |
| `runs/<run-id>/` | One benchmark execution: `manifest.yaml`, results, traces, `report.md` |
| `candidates/<slug>-<sha>/` | Isolated candidate: `candidate/`, `manifest.yaml`, `diff.patch`, `notes.md` |
| `best/` | Snapshot of the current best harness + its manifest and pointers |
| `history/` | Append-only experiment log, one entry per iteration |

In this DotFiles repository the lab lives at `.config/opencode/harness-lab/`. In a normal project it is `.opencode/harness-lab/`.

The **global lab** for improving the Meta-Harness itself (the evolver's own instructions, the auditor, shared skills and procedures) lives at `~/.local/share/opencode/harness/` and contains `registry.yaml`, `knowledge/`, `global-lab/`, `locks/` and `sessions/`. That directory is runtime state and is not versioned; shareable templates are in `.config/opencode/harness-templates/`. Project-specific changes stay in the project lab; shared changes go to the global lab. Acquire `locks/<lab-id>.lock` before an experiment and release it after.

## Starting a session

OpenCode discovers agents from `~/.config/opencode/agents/` and project `.opencode/agents/`. This repository manages the global config, so the agents are available everywhere after the DotFiles symlinks are in place (`autorun.sh → links()`).

```sh
# from the repository you want to optimize
opencode --agent harness-evolver
# or headless
opencode run --agent harness-evolver "initialize"
```

Then use the natural-language commands: `initialize`, `baseline`, `analyze`, `evolve`, `evolve 3`, `status`, `rollback`, `report`, plus `check` and `autonomous` (below).

Config changes are reloaded live, but a **running session never reloads its own agent**: every benchmark run must be a fresh session.

## Autonomous trigger evaluation

The evolver is not a resident daemon — it runs inside sessions — so autonomy means it evaluates its own triggers at the start of every session (Phase 0 in the agent definition) and acts on the outcome without being told `evolve`:

- **Decisions:** `NOOP`, `BASELINE_DUE`, `EVOLVE_DUE`, `AUDIT_PENDING`, `COOLDOWN`, `ESCALATE`, from the evidence-only trigger table (drift, missing official baseline, pending audit, measured regression, repeated failure class, broken proof mechanics, stale baseline) defined in the agent and `specs/harness-evolver-autonomy.md`.
- **Policy:** thresholds and budgets live in `.config/opencode/harness-templates/autonomy.yaml` (runtime/labs overrides win, in that order).
- **State:** per-lab decisions, cooldowns and pointers live only in `~/.local/share/opencode/harness/autonomy-state.yaml` — runtime state, never versioned. Acted evaluations also write `runs/<date>-trigger-<decision>/trigger-evaluation.yaml`.
- **Ceiling and budget:** without asking, an autonomous run may baseline, diagnose, build and audit one candidate, and snapshot `best/`; applying changes to the live tracked config always needs explicit user confirmation. One autonomous iteration per run, then the policy cooldown (default 24h). Explicit `baseline`/`evolve` commands override the decision for that session and are recorded as overrides.
- **Commands:** `check` evaluates and records only; `autonomous` evaluates and acts; `status` includes the last trigger decision and cooldown.
- **Tray switch:** the opencode tray menu ("Auto-evolve harness") and the listener's `POST /harness-autonomy` set `enabled:` in the runtime `autonomy.yaml`; `false` makes Phase 0 record `NOOP`/`autonomy_disabled_by_tray` (explicit chat commands still override). Absent file/key = on.

## Reproducibility contract

Each run records in `manifest.yaml`:

- OpenCode version (`opencode --version`)
- provider / model / variant and any request settings (`opencode debug config`)
- permissions and enabled agents/MCP servers
- git commit + hash of the harness files under test
- benchmark version and hash of `tasks.yaml`
- environment notes (OS, tools available)

Baseline and candidate must share the same manifest except for the harness change under test.

## Running a candidate in isolation

Never edit the live harness to test it. A file under `candidates/` is not an agent: materialize it in a throwaway project and prove OpenCode resolves the candidate.

1. Create a temp project: `/tmp/opencode/harness-eval-<id>/` (or a detached git worktree when tasks need the real repository).
2. Copy the candidate into its project-local config, mirroring real paths: `.opencode/agents/`, `.opencode/skills/`, `.opencode/opencode.jsonc`.
3. From the temp directory, dump the resolved configuration:

```sh
opencode debug agents > runs/<run-id>/load-proof.json
```

4. Assert the candidate marker is present (and, for a replacement, that the original prompt is gone):

```sh
jq -e '.[] | select(.name == "<agent>") | .system | contains("CANDIDATE_MARKER_<id>")' runs/<run-id>/load-proof.json
```

If the assertion fails, the candidate was not loaded: abort instead of measuring the old harness.

5. Runtime canary (proves execution, not just resolution): give the candidate prompt a deterministic marker that appears **only** in the system prompt, then run a fresh session with a fixed model under a private server:

```sh
OPENCODE_DB=<temp>/opencode.db opencode run --standalone \
  --agent <agent> --model <provider/model#variant> \
  --format json --archived "<request without the marker>"
```

Assert the marker in the output. If a model call is not permitted, record that the runtime canary was not run: `debug agents` alone does not prove execution.

6. Database: prefer the temporary `OPENCODE_DB`. If authentication needs the original database, document it and the session writes; never copy credentials.

7. Config leak check: from the temp directory run `opencode debug config` and `opencode debug paths`; no unexpected `/etc/opencode` or ancestor-project config may appear. Discovery walks from the filesystem root to the current directory, so a temp project under `$HOME` also loads `~/.opencode` if present; prefer `/tmp/opencode`.

8. Only then run the benchmark with fresh sessions per task:

```sh
opencode run --agent <agent> --model <provider/model#variant> --format json --archived "<task prompt>"
```

Export the trace for diagnosis:

```sh
opencode session list
opencode session export <session-id> > runs/<run-id>/traces/<task-id>.json
```

Deterministic assertions are the source of truth. An LLM judge may supplement, never replace, them. Repeat runs when variability matters and report median and spread. A run that fails for environment reasons is marked invalid, not counted as a candidate success or failure.

Verified on OpenCode 2.5.1: in a temp project, a new `.opencode/agents/probe-candidate.md` appeared as its own agent, and a same-ID `harness-evolver.md` replaced the global system prompt (resolved length 98 with the candidate marker instead of the global 2530 characters), while the unrelated global `harness-auditor` stayed visible.

## Promotion

A candidate is promoted only if:

1. the gain is reproducible on the validation split;
2. no critical capability regressed;
3. tests/benchmark were not weakened;
4. cost (tokens, time, complexity) is justified;
5. `harness-auditor` returns `APPROVED`.

Promotion writes a snapshot to `best/` and an entry to `history/`. Applying it to the live config needs explicit user confirmation; in this repo it means editing the tracked files and syncing.

## Retention and secrets

- Keep manifests, diffs, summaries and traces needed to reproduce a comparison.
- Never store API keys, tokens, credentials, or `.env` contents. Redact traces before saving.
- Large raw traces may be pruned once the summary and evidence hashes are recorded.

## Status of the benchmark

`tasks.yaml` ships as **seed** tasks. `initialize` must adapt them to the current repository, validate that each verification command actually exists and runs, and mark anything unverifiable as such. No measurements are invented: a task without reliable verification is either manual with a documented protocol or excluded.
