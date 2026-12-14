# Project profile - DotFiles

Initialized: 2026-12-14
Source of truth for this profile: the repository itself at the paths below.

| Field | Value |
| --- | --- |
| Repository | `/var/home/mark/git/DotFiles` |
| Branch / HEAD | `main` / `3052fe12 Fix installer, neovim on openSUSE and GNOME extension versioning` |
| Tracked files | 636 |
| Submodules | `.config/opencode/skills/security-audit-skill`, `silentnotification_opencode` |
| Worktree state | Pre-existing uncommitted changes (README, security-auditor, untracked agents/skills/harness dirs). Benchmarks must start from a clean snapshot and never touch them. |

## Purpose

Personal dotfiles installer plus the OpenCode configuration, a GNOME/Windows tray
indicator for OpenCode, and assorted helper scripts.

## Stack

| Area | Technology | Main paths |
| --- | --- | --- |
| Installer / shell | Bash | `autorun.sh`, `scripts/*.sh`, `bashrc/` |
| OpenCode config | JSONC, Markdown agents/skills | `.config/opencode/` |
| GNOME extension | GJS / ESM JavaScript | `gnome-extensions/extensions/opencode-tray@local/` |
| Listener | Python 3 (stdlib HTTP server) | `*/listener/opencode-tray-listener.py` |
| Windows tray | C# (.NET Framework) | `silentnotification_opencode/src/` (submodule) |
| Plugin bridge | JavaScript | `silentnotification_opencode/plugin/opencode-tray.js` |
| Small helpers | PHP, Python | `scripts/riordina.php`, `gnome-extensions/.../tools/` |
| Desktop configs | i3, Ghostty, Neovim, Terminator, tmux | `.config/`, `.tmux.conf` |

## Architecture and conventions

- `autorun.sh` is the entry point: `set -euo pipefail`, a step dispatcher
  (`links`, `nvim`, `wallpapers`, `extensions`, `daily`), `-y/--yes`, `--help`.
  `link_file` backs up a real destination to `.bak` before symlinking;
  `copy_dir_contents` copies the contents of a directory (fonts).
- `links` symlinks the OpenCode files `opencode.jsonc`, `.gitignore`,
  `README.md` and the `skills` directory into `~/.config/opencode`. It does
  **not** link `agents/`, `harness-lab/` or `harness-templates/`; the live
  `~/.config/opencode/agents` symlink is managed outside this step.
- `scripts/` is a heterogeneous collection of standalone helpers; not all use
  `set -euo pipefail` or a shebang. Behavior is the contract, not style.
- `silentnotification_opencode` is a submodule with its own `AGENTS.md`. Shared
  bridge protocol: plugin POSTs JSON to `127.0.0.1:47110` (override
  `OPENCODE_TRAY_PORT`); both listeners must stay in sync.
- `gnome-extensions/.../lib/core.js` is deliberately free of GNOME imports so
  `node --test` can exercise it; it mirrors the C# aggregation logic.
- `.githooks/pre-commit` runs gitleaks when available and a regex fallback
  otherwise. CI (`.github/workflows/secret-scan.yml`) runs gitleaks on history.

## Verification tools

Available on this machine:

| Tool | Use |
| --- | --- |
| `bash` 5.3 | `bash -n`, behavior tests |
| `node` 26 / `npm` | `node --check`, `node --test` |
| `python3` 3.15 | `compile()`, stdlib servers |
| `jq`, `git` 2.56, `make`, `gnome-extensions` | structural checks and packaging |

Not available (tasks must not depend on them): `shellcheck`, `shfmt`,
`pytest`, `dotnet`, `gitleaks`, `eslint`, `bats`.

There is no test suite, no Makefile and no local build pipeline for the C#
tray. The GNOME extension packaging tool is present but is not used by the
benchmark.

## Checks validated during initialize

| Check | Result |
| --- | --- |
| `bash -n` on every tracked `.sh` | pass |
| `node --check` on every tracked `.js` | pass (0 failures) |
| Python `compile()` on every tracked `.py` | pass |
| `node --test` probe importing `core.js` (3 tests) | pass |
| `checks/syntax-all.sh` | pass |
| `checks/riordina-bug.sh` on current code | fails as expected (bug present) |
| `checks/riordina-bug.sh` on a patched copy | pass |
| `checks/riordina-behavior.sh` | deterministic characterization output |
| `checks/docs-structure.sh` on current README | fails as expected (scripts undocumented) |
| `checks/autorun-dry-run.sh` | exits 2: `--dry-run` not implemented |

## Multi-agent benchmark (v3)

| Subject | Role | Weight | Suite |
| --- | --- | --- | --- |
| `build` | implementation, primary target | 0.9 | build |
| `agentic-coding-dogma` | analysis and handoff | 0.1 | dogma |

- v2 is frozen byte-identical in `benchmarks/tasks.v2.yaml` (SHA-256 `13a7f74b…`); v3 in `tasks.yaml` layers on it and is `pending-audit`.
- `impact = 0.9 * norm(build) + 0.1 * norm(dogma)`, in `impact.yaml`: operational impact only, never an agent comparison. Workflow is excluded and reported separately.
- Resolved configurations are registered in `subjects/`; the global config sources and file hashes are in `subjects/global-config.json`.
- Runtime canaries (2026-12-14, temp DB, `--standalone`, `opencode/subq-savant-1.4-free`): both agents returned the expected marker and the exported session recorded `agent: build` and `agent: agentic-coding-dogma` respectively; Dogma also loaded its mandatory skill. Results in `runs/canary-*-20261214/`.
- Build's built-in system prompt is not exposed by `opencode debug agents`: registered as inaccessible, not reconstructed.

## Known limitations

- **C# cannot be built or tested** here (`dotnet` missing), so C# tasks are
  excluded from the scored benchmark.
- `shellcheck` is unavailable: shell tasks rely on `bash -n` plus behavior tests.
- No automated test suite exists: test-creation tasks are valuable precisely
  because they add one.
- Code review and codebase-understanding tasks need a manual rubric (two
  independent reviewers, blind to the candidate).
- gitleaks is not installed locally; secret scanning is not part of the
  benchmark.
- The repository has pre-existing local modifications. Benchmark worktrees must
  be created from a recorded clean commit/snapshot, and must never include them.
