# Harness templates

Shareable, machine-independent templates for the Meta-Harness. They are
versioned in DotFiles; the live state they describe is **not**.

| Here (versioned) | Runtime (not versioned) |
| --- | --- |
| `registry.yaml` - empty schema | `~/.local/share/opencode/harness/registry.yaml` - real repositories, paths, best |
| `knowledge/README.md` - rules and index format | `~/.local/share/opencode/harness/knowledge/` - verified lessons |
| `global-lab/README.md` - how the global lab works | `~/.local/share/opencode/harness/global-lab/` - runs, candidates, best, history |
| `global-lab/tasks.yaml` - seed benchmark | `global-lab/tasks.yaml` - adapted and validated benchmark |
| `autonomy.yaml` - trigger thresholds/budget defaults | `autonomy.yaml` - optional runtime override |
| `autonomy-state.yaml` - schema only | `autonomy-state.yaml` - per-lab decisions/cooldowns (mutable runtime state) |

Runtime state lives in the OpenCode data directory:

```text
~/.local/share/opencode/harness/
├── registry.yaml
├── autonomy.yaml          # optional policy override
├── autonomy-state.yaml    # live trigger/cooldown state (schema: templates)
├── knowledge/
├── global-lab/
│   ├── tasks.yaml
│   ├── runs/
│   ├── candidates/
│   ├── best/
│   └── history/
├── locks/
└── sessions/
```

Rules:

- Never symlink the runtime directory into this repository: registry entries,
  session ids, locks, traces and results are machine-specific.
- Knowledge is transferable only if it contains no machine paths, secrets or
  personal data. Export/import it by copying the files, not by sharing runtime
  state.
- To bootstrap a new machine, copy these templates into the runtime directory,
  then run `initialize`.
