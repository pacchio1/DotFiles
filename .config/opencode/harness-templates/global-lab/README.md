# Global Harness Lab

Optimization workspace for the **global Meta-Harness itself**: the
`harness-evolver` and `harness-auditor` agents, shared skills, procedures,
benchmark methodology, and verification helpers.

The project lab (`.config/opencode/harness-lab/` in this repo, or
`.opencode/harness-lab/` in a normal project) optimizes a single repository's
harness. This global lab optimizes what is shared across every project.

Location: `~/.local/share/opencode/harness/global-lab/`

This is runtime state (machine-specific paths, sessions, locks, traces) and is
**not versioned**. Shareable templates live in `.config/opencode/harness-templates/`
in the DotFiles repository. Never symlink the runtime directory into the repo.

## Layout

| Path | Purpose |
| --- | --- |
| `tasks.yaml` | Meta-harness benchmark (seed, must be validated by `initialize`) |
| `runs/` | Baseline and candidate runs with manifests, traces and reports |
| `candidates/` | Isolated candidate versions of global agents/skills/procedures |
| `best/` | Snapshot of the best global harness |
| `history/` | Append-only experiment log |

Related global paths:

| Path | Purpose |
| --- | --- |
| `registry.yaml` | Index of repositories, their labs, and the global best |
| `knowledge/` | Evidence-backed cross-project lessons |
| `locks/` | One lock per lab to prevent concurrent experiments |
| `sessions/` | Session IDs, temp workdirs and trace references |

## Rules

- The same invariants as the project lab apply: fixed model during an experiment,
  no benchmark gaming, no secrets, no remote side effects, promotion only with
  evidence and auditor approval.
- A global change is riskier than a project change: it affects every future
  session. Require validation on more than one repository/task family before
  promotion.
- Never edit the live global agents to test them. Materialize candidates in a
  temporary project and prove they are loaded (see below).
- `registry.yaml` and `knowledge/` are the durable memory: update them after every
  promoted or rejected experiment.

## Proving a candidate is actually loaded

A file under `candidates/` is not an OpenCode agent. The candidate must be
materialized into a temporary project's project-local config, which OpenCode
merges over the global config.

Verified mechanism (OpenCode 2.5.1):

1. Create a temp project, e.g. `/tmp/opencode/harness-eval-<id>/`.
2. Copy candidate files to `<temp>/.opencode/agents/<name>.md` (and
   `.opencode/skills/...`, `.opencode/opencode.jsonc` when the candidate changes
   those).
3. From the temp directory, run `opencode debug agents` and inspect the resolved
   definition. Project-local definitions are discovered and merged over global
   ones: scalar fields (such as `system`) are replaced by the later definition,
   while permission rules append.
4. Assert on machine-readable output, for example:

```sh
cd /tmp/opencode/harness-eval-<id>
opencode debug agents | jq -e '.[] | select(.name == "harness-evolver") | .system | contains("CANDIDATE_MARKER_<id>")'
```

5. Save the resolved JSON as `runs/<id>/load-proof.json`. If the marker is
   missing, the candidate was **not** loaded: abort the evaluation instead of
   measuring the old harness.
6. Optional end-to-end canary: give the candidate prompt a deterministic unique
   reply and run

```sh
OPENCODE_DB=<temp>/opencode.db opencode run --standalone --agent <agent> \
  --model <provider/model#variant> --format json --archived "<canary prompt>"
```

   then assert the marker in the output. The marker must exist only in the
   system prompt, never in the user message.
7. Prefer a temporary `OPENCODE_DB` with `--standalone`. If authentication needs
   the original database, document it and the session writes; never copy
   credentials.
8. From the temp directory, check `opencode debug config` and
   `opencode debug paths` for unexpected `/etc/opencode` or ancestor config.
   Discovery walks from the filesystem root to the current directory, so a temp
   project under `$HOME` also loads `~/.opencode` if present; prefer
   `/tmp/opencode`.

A verified probe on this machine showed both cases: a new candidate ID appears as
its own agent, and a same-ID file replaces the global `system` prompt
(`SYSTEM_LEN=98` with the candidate marker instead of the global 2530-character
prompt), while unrelated global agents remain visible.

A runtime canary (`runs/canary-9f3a/`) then proved execution: with a fresh
`OPENCODE_DB`, `--standalone`, fixed provider/model and a user message that did
not contain the marker, the model replied exactly `CANARY_MARKER_9f3a`. The temp
DB was created at the override path; the main DB was not written during the run.
