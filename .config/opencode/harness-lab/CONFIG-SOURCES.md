# Config sources during benchmarks

Verified on OpenCode 2.5.1 with `opencode debug config` and `opencode debug paths`.

## Project Lab: shared global config is allowed

Purpose: optimize this repository's harness. The global configuration is a shared
dependency and stays **identical** between baseline and candidate.

Observed when running in this repository:

| Source | Path | Notes |
| --- | --- | --- |
| Global document | `~/.config/opencode/opencode.jsonc` | includes the playwright MCP server |
| Global directory | `~/.config/opencode/` | agents, skills, commands, plugins |
| Ancestor directory | `~/.opencode/` | loaded because it is an ancestor of the cwd; currently only `bin/`, no config |
| System directory | `/etc/opencode` | absent on this machine; if present it has the highest precedence |

Rules:

- Record every source and the resolved config hash in `manifest.yaml`.
- Baseline and candidate must see the same global config, permissions, MCP
  servers, model and variant.
- Never edit global config as part of an experiment. Only the isolated candidate
  may differ.

## Global Lab: global config must be isolated

Purpose: test changes to the core agent itself, without the live global config.

### Negative result: XDG_CONFIG_HOME is not enough

Setting `XDG_CONFIG_HOME=<temp>` did **not** change the resolved sources: OpenCode
still read `~/.config/opencode`. Do not rely on it for isolation.

### Verified isolation: HOME + --standalone

```sh
HOME=<temp-home> opencode --standalone debug config
```

resolved to only:

```text
<temp-home>/.config/opencode
<temp-project>/.opencode
```

`--standalone` is required: with a different HOME the CLI does not find the
running shared service registration and otherwise tries to start a second server
on the port already in use.

### Database isolation

```sh
OPENCODE_DB=<temp>/opencode.db opencode run --standalone ...
```

- Confirmed by `opencode debug paths` (`db` points at the override).
- The approved canary created a fresh database at the override path and did not
  write the main database (`~/.local/share/opencode/opencode.db`).
- Default database: `~/.local/share/opencode/opencode.db`.

### Credentials

- Never copy, print or store credentials, auth files or tokens.
- A fresh empty database was sufficient for `opencode/subq-savant-1.4-free` in
  the canary, so no credential reuse was needed for that provider.
- If a provider requires auth that only exists in the original database, say so
  explicitly, document the session writes that follow, and do not perform
  destructive operations on the original database.

## Manifest requirements

For both labs, `manifest.yaml` records: OpenCode version, provider, model,
variant, resolved config sources, permissions, MCP servers, database path
(or "temporary"), harness file hashes and the benchmark hash.

## Per-agent resolved configuration

The benchmark now tracks two subjects. Their resolved definitions are registered
in `harness-lab/subjects/`:

- `build/resolved.json`: id `build`, mode `primary`, model inherited, 7 permission
  rules, request empty. The built-in system prompt is not accessible.
- `agentic-coding-dogma/resolved.json`: id `agentic-coding-dogma`, mode `all`,
  model inherited, 12 permission rules (including its skill and the explore/general
  subagents), exact system prompt SHA-256.
- `global-config.json`: resolved config sources, provider ids, MCP server names
  and SHA-256 of the global config files. Provider endpoints, headers and auth
  material are deliberately excluded.

Both canaries used a temporary `OPENCODE_DB` and `--standalone`; the exported
session agent field is the exact identity proof. Re-capture these files before any
official baseline: drift invalidates the run.
