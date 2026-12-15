# Linux / GNOME port of opencode-tray

GNOME Shell extension (45-50) that mirrors the Windows tray in
`src/OpencodeTray.cs`: same states, same menu, same cost accounting and same
cost report. Only the shell integration differs (panel indicator instead of
the notification area).

## Architecture

- **Plugin** (`plugin/opencode-tray.js`): unchanged on both platforms. POSTs
  JSON to `127.0.0.1:47110`.
- **Listener** (`listener/opencode-tray-listener.py`): the Linux equivalent of
  the Windows `StateServer`. Validates the POST, adds `receivedAt` when the
  sender has no `ts`, and writes the state file atomically
  (`/tmp/opencode-tray-state.json` by default, `OPENCODE_TRAY_STATE_FILE` to
  override).
- **Model** (`lib/core.js`): pure-JS port of `ModelStat`, `SessionStat`,
  `Instance` and `TrayApp` from the C# tray. It has no GNOME imports, so it is
  tested with Node on any platform.
- **Extension** (`extension.js`): GNOME shell only: icon, menu, notifications,
  sound, autostart, panel position and the cost window.

## Behaviour parity with Windows

| Windows (`OpencodeTray.cs`) | GNOME |
| --- | --- |
| Icon black / green / yellow / red | `assets/icon-{idle,working,attention,quota}.svg` |
| Worst state across instances | `TrayModel.recompute()` in `lib/core.js` |
| Session timeout `heartbeatTimeoutSec` | same, using payload `ts`/`receivedAt` |
| Cost as delta of cumulative values | same (`deltaModel`) |
| Restart of opencode: totals never go backwards | `absolute` delta branch |
| "Reset cost count" baseline | `cost-base.json` |
| Totals and last values survive a tray restart | `cost-totals.json` |
| `cost-base.txt` / `cost-totals.txt` | JSON equivalents (same data) |
| Project list sorted by last activity | same (`instanceList`), only live non-idle instances |
| Per-project cost in the project list | removed in both; it stays in the cost report |
| Home/root sessions are not projects | same filter in plugin, C# and `core.js` |
| Cost report (models, tokens, 24h, 7d, projection) | same text, `buildReport()` |
| Notification popup / warning sound | `Main.notify` / `canberra-gtk-play` |
| Start with Windows | autostart `.desktop` ("Avvia con la sessione") |
| `--test-attention` etc. | `tools/send-test-state.py` |
| Panel position | GNOME-only extra (left / center / right) |

Blinking is intentionally not implemented on GNOME: the icon keeps a fixed
colour (the "flash" switch is kept for menu parity but has no visual effect).

The "Auto-evolve harness" switch turns the Meta-Harness auto-evolution
(harness-evolver Phase 0) on/off; it writes the `enabled:` key of
`~/.local/share/opencode/harness/autonomy.yaml` (absent file/key = on). The
listener exposes the same switch at `POST /harness-autonomy
{"enabled": true|false}` (and `GET` to read it), localhost only, for tray
apps that cannot write the file directly.

## Files written

| File | Content |
| --- | --- |
| `/tmp/opencode-tray-state.json` | last payload from the plugin (atomic) |
| `~/.config/opencode-tray/settings.json` | port, popup, sound, timeout, autostart, position |
| `~/.config/opencode-tray/cost-totals.json` | accumulated totals per project/model + last cumulative values per session |
| `~/.config/opencode-tray/cost-base.json` | baseline of "Reset cost count" |
| `~/.config/opencode-tray/cost-report.txt` | last generated cost report |
| `~/.config/opencode-tray/tray.log` | state changes and autostart events |
| `~/.local/share/opencode/harness/autonomy.yaml` | harness auto-evolve switch (`enabled:`), written by the tray toggle / listener endpoint |

`OPENCODE_TRAY_CONFIG_DIR` overrides the config directory (used by tests).

## Installation

```bash
bash install-linux.sh
# then reload GNOME Shell: Alt+F2 r (X11) or disconnect/reconnect (Wayland)
```

Manual start / fake state:

```bash
bash linux-start.sh
python3 ~/.local/share/gnome-shell/extensions/opencode-tray@local/tools/send-test-state.py attention
```

## Tests

```bash
node --test "tests/**/*.test.mjs"      # model, plugin, listener, static checks
python3 -m unittest discover -s tests  # listener autonomy endpoint (temp files, ephemeral port)
bash tests/gnome/nested-session.sh     # real nested GNOME Shell (Linux only)
```

See `tests/gnome/README.md` for details.
