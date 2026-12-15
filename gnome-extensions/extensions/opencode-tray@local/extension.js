/* opencode-tray - GNOME Shell 45+ extension
 *
 * Bridge: plugin opencode-tray.js -> HTTP POST 127.0.0.1:47110
 *         -> python listener -> /tmp/opencode-tray-state.json
 *         -> this extension reads the file every 2s.
 *
 * The aggregation (sessions, cost deltas, baselines, report) lives in
 * lib/core.js, a pure-JS port of src/OpencodeTray.cs. This file is only the
 * GNOME shell: icon, menu, notifications, autostart and the cost window.
 *
 * States: idle (black) / working (green) / attention (yellow) / quota (red).
 */

import GObject from 'gi://GObject';
import St from 'gi://St';
import GLib from 'gi://GLib';
import Gio from 'gi://Gio';

import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import * as PanelMenu from 'resource:///org/gnome/shell/ui/panelMenu.js';
import * as PopupMenu from 'resource:///org/gnome/shell/ui/popupMenu.js';

import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

import * as Core from './lib/core.js';

const STATE_FILE = GLib.getenv('OPENCODE_TRAY_STATE_FILE') || '/tmp/opencode-tray-state.json';
const CONFIG_DIR = GLib.getenv('OPENCODE_TRAY_CONFIG_DIR') ||
    GLib.get_home_dir() + '/.config/opencode-tray';
const SETTINGS_FILE = CONFIG_DIR + '/settings.json';
const TOTALS_FILE = CONFIG_DIR + '/cost-totals.json';
const BASE_FILE = CONFIG_DIR + '/cost-base.json';
const REPORT_FILE = CONFIG_DIR + '/cost-report.txt';
const LOG_FILE = CONFIG_DIR + '/tray.log';
const AUTOSTART_FILE = GLib.get_home_dir() + '/.config/autostart/opencode-tray.desktop';
// Meta-Harness autonomy switch shared with harness-evolver Phase 0 (the
// `enabled:` key). The listener also exposes it as POST /harness-autonomy.
const HARNESS_AUTONOMY_FILE = GLib.getenv('OPENCODE_HARNESS_AUTONOMY_FILE') ||
    GLib.get_home_dir() + '/.local/share/opencode/harness/autonomy.yaml';

// Panel position on the right: 4 = fourth icon from the left.
const PANEL_INDEX = 4;

const POSITIONS = {
    left: {section: 'right', index: 0},
    center: {section: 'center', index: 0},
    right: {section: 'right', index: PANEL_INDEX},
};

// Position from the raw settings: the "index" key overrides the default so
// the left position is configurable on GNOME too.
function positionOf(raw) {
    const s = raw ?? {};
    const cfg = {...(POSITIONS[s.position] ?? POSITIONS.right)};
    const index = Number(s.index);
    if (Number.isFinite(index)) cfg.index = Math.max(0, Math.trunc(index));
    return cfg;
}

const encoder = new TextEncoder();
const decoder = new TextDecoder('utf-8');

function decode(bytes) {
    if (bytes instanceof Uint8Array) return decoder.decode(bytes);
    return decoder.decode(bytes.get_data());
}

function readJson(path) {
    try {
        const file = Gio.File.new_for_path(path);
        if (!file.query_exists(null)) return null;
        const [ok, contents] = file.load_contents(null);
        if (!ok || !contents) return null;
        return JSON.parse(decode(contents));
    } catch (e) {
        logError(`readJson ${path}`, e);
        return null;
    }
}

function ensureDir(path) {
    try {
        const dir = Gio.File.new_for_path(path);
        if (!dir.query_exists(null)) dir.make_directory_with_parents(null);
    } catch (e) {
        logError(`ensureDir ${path}`, e);
    }
}

function readText(path) {
    try {
        const file = Gio.File.new_for_path(path);
        if (!file.query_exists(null)) return null;
        const [ok, contents] = file.load_contents(null);
        if (!ok || !contents) return null;
        return decode(contents);
    } catch (e) {
        logError(`readText ${path}`, e);
        return null;
    }
}

function writeText(path, text) {
    try {
        const at = Math.max(path.lastIndexOf('/'), path.lastIndexOf('\\'));
        if (at > 0) ensureDir(path.substring(0, at));
        Gio.File.new_for_path(path).replace_contents(
            encoder.encode(text), null, false,
            Gio.FileCreateFlags.REPLACE_DESTINATION, null);
        return true;
    } catch (e) {
        logError(`writeText ${path}`, e);
        return false;
    }
}

function writeJson(path, obj) {
    return writeText(path, JSON.stringify(obj, null, 2));
}

function shellQuote(text) {
    return "'" + String(text).replace(/'/g, "'\\''") + "'";
}

function openFolder(path) {
    try {
        Gio.AppInfo.launch_default_for_uri(Gio.File.new_for_path(path).get_uri(), null);
    } catch (e) {
        logError(`openFolder ${path}`, e);
    }
}

function appendLog(message) {
    try {
        ensureDir(CONFIG_DIR);
        const stream = Gio.File.new_for_path(LOG_FILE)
            .append_to(Gio.FileCreateFlags.NONE, null);
        const stamp = new Date().toISOString().replace('T', ' ').slice(0, 19);
        stream.write_all(encoder.encode(`${stamp}  ${message}\n`), null);
        stream.close(null);
    } catch (_e) {
        // ultima spiaggia: il log su file non è scrivibile, resta la console
        try {
            console.error(`[opencode-tray] log non disponibile: ${message}`);
        } catch (_e2) {}
    }
}

// Osservabilità (Fase 2): ogni eccezione non gestita finisce nel log con lo
// stack trace. Le ripetizioni consecutive identiche non riempiono il log
// (il polling gira ogni 2 s).
let _lastError = null;
let _errorRepeat = 0;
function logError(scope, e) {
    const key = `${scope}|${e && e.message ? e.message : e}`;
    if (key === _lastError) {
        _errorRepeat++;
        return;
    }
    if (_errorRepeat > 0) {
        appendLog(`ERRORE (stesso errore ripetuto ${_errorRepeat} volte)`);
        _errorRepeat = 0;
    }
    _lastError = key;
    const stack = e && e.stack ? ` | ${String(e.stack).replace(/\s*\n\s*/g, ' | ')}` : '';
    appendLog(`ERRORE ${scope}: ${e && e.message ? e.message : e}${stack}`);
}

// Reads the atomic state file and its mtime (used when the payload has no ts).
function readStateFile() {
    try {
        const file = Gio.File.new_for_path(STATE_FILE);
        if (!file.query_exists(null)) return null;
        const [ok, contents] = file.load_contents(null);
        if (!ok || !contents) return null;
        let mtime = 0;
        try {
            const info = file.query_info('time::modified', Gio.FileQueryInfoFlags.NONE, null);
            mtime = Number(info.get_attribute_uint64('time::modified')) * 1000;
        } catch (_e) {
            // mtime facoltativo: senza, il payload usa il proprio "ts"
        }
        return {data: JSON.parse(decode(contents)), mtime};
    } catch (e) {
        logError(`readStateFile ${STATE_FILE}`, e);
        return null;
    }
}

const Indicator = GObject.registerClass(
class OpencodeTrayIndicator extends PanelMenu.Button {
    _init(extension) {
        super._init(0.0, 'opencode-tray', false);
        this._ext = extension;
        this._settings = Core.parseSettings(readJson(SETTINGS_FILE) || {});

        this._state = 'idle';
        this._reason = '';
        this._model = new Core.TrayModel({homeDir: GLib.get_home_dir()});
        // bases first, then totals: same order as the Windows startup
        const bases = readJson(BASE_FILE);
        if (bases) this._model.loadBasesJSON(bases);
        const totals = readJson(TOTALS_FILE);
        if (totals) this._model.loadTotalsJSON(totals);
        this._savedTotals = JSON.stringify(this._model.toTotalsJSON());

        this._icon = new St.Icon({
            gicon: Gio.icon_new_for_string(this._ext.path + '/assets/icon-idle.svg'),
            style_class: 'system-status-icon opencode-tray-icon',
        });
        this.add_child(this._icon);

        // --- menu (same items and order as the Windows tray) ---
        this._statusItem = new PopupMenu.PopupMenuItem('status: inactive', {reactive: false});
        this.menu.addMenuItem(this._statusItem);

        this._costItem = new PopupMenu.PopupMenuItem('opencode: ca. 0.00 $', {reactive: false});
        this.menu.addMenuItem(this._costItem);

        this._timeItem = new PopupMenu.PopupMenuItem(
            'tempo: thinking 0% - comando 0% - edit 0%', {reactive: false});
        this.menu.addMenuItem(this._timeItem);

        this._projectsItem = new PopupMenu.PopupSubMenuMenuItem('Istanze opencode (0)');
        this.menu.addMenuItem(this._projectsItem);

        this.menu.addMenuItem(new PopupMenu.PopupSeparatorMenuItem());

        this._resetItem = new PopupMenu.PopupMenuItem('Azzera conteggio costi');
        this._resetItem.connect('activate', () => this._onReset());
        this.menu.addMenuItem(this._resetItem);

        this._infoItem = new PopupMenu.PopupMenuItem('Info costi (modello - token)');
        this._infoItem.connect('activate', () => this._onInfo());
        this.menu.addMenuItem(this._infoItem);

        this.menu.addMenuItem(new PopupMenu.PopupSeparatorMenuItem());

        this._posItem = new PopupMenu.PopupSubMenuMenuItem('Posizione nel pannello');
        this._posItems = {};
        const posLabels = {
            left: 'Left',
            center: 'Center (next to clock)',
            right: 'Right',
        };
        for (const key of ['left', 'center', 'right']) {
            const it = new PopupMenu.PopupMenuItem(posLabels[key]);
            it.connect('activate', () => this._moveTo(key));
            this._posItems[key] = it;
            this._posItem.menu.addMenuItem(it);
        }
        this.menu.addMenuItem(this._posItem);
        this._refreshPosition();

        this.menu.addMenuItem(new PopupMenu.PopupSeparatorMenuItem());

        this._balloonItem = new PopupMenu.PopupSwitchMenuItem(
            'Popup di notifica', !!this._settings.balloon);
        this._balloonItem.connect('toggled', (_i, v) => this._setOpt('balloon', v));
        this.menu.addMenuItem(this._balloonItem);

        this._soundItem = new PopupMenu.PopupSwitchMenuItem(
            'Suono di avviso', !!this._settings.sound);
        this._soundItem.connect('toggled', (_i, v) => this._setOpt('sound', v));
        this.menu.addMenuItem(this._soundItem);

        // Kept for parity with the Windows menu; on GNOME the colour is fixed
        // (no blink) by design, so this switch has no visual effect.
        this._flashItem = new PopupMenu.PopupSwitchMenuItem(
            'Icona lampeggiante in attesa', !!this._settings.flash);
        this._flashItem.connect('toggled', (_i, v) => this._setOpt('flash', v));
        this.menu.addMenuItem(this._flashItem);

        this._autostartItem = new PopupMenu.PopupSwitchMenuItem(
            'Avvia con la sessione', !!this._settings.startWithSession);
        this._autostartItem.connect('toggled', (_i, v) => this._setOpt('startWithSession', v));
        this.menu.addMenuItem(this._autostartItem);

        this._autonomyItem = new PopupMenu.PopupSwitchMenuItem(
            'Auto-evolve harness', this._autonomyEnabled());
        this._autonomyItem.connect('toggled', (_i, v) => this._setAutonomyEnabled(v));
        this.menu.addMenuItem(this._autonomyItem);

        this.menu.addMenuItem(new PopupMenu.PopupSeparatorMenuItem());

        this._cfgItem = new PopupMenu.PopupMenuItem('Apri configurazione opencode');
        this._cfgItem.connect('activate', () =>
            openFolder(GLib.get_home_dir() + '/.config/opencode'));
        this.menu.addMenuItem(this._cfgItem);

        this._instItem = new PopupMenu.PopupMenuItem('Apri cartella estensione');
        this._instItem.connect('activate', () => openFolder(this._ext.path));
        this.menu.addMenuItem(this._instItem);

        this._logItem = new PopupMenu.PopupMenuItem('Apri configurazione tray');
        this._logItem.connect('activate', () => openFolder(CONFIG_DIR));
        this.menu.addMenuItem(this._logItem);

        this.menu.addMenuItem(new PopupMenu.PopupSeparatorMenuItem());

        this._exitItem = new PopupMenu.PopupMenuItem('Esci');
        this._exitItem.connect('activate', () => {
            if (this._ext) {
                try {
                    this._ext.disable();
                } catch (e) {
                    logError('exit disable', e);
                }
            }
        });
        this.menu.addMenuItem(this._exitItem);

        this._applyState();
        this._poll();
        this._pollId = GLib.timeout_add_seconds(
            GLib.PRIORITY_DEFAULT, 2, () => {
                this._poll();
                return GLib.SOURCE_CONTINUE;
            });
    }

    _refreshPosition() {
        const pos = readJson(SETTINGS_FILE)?.position ?? 'right';
        for (const [key, item] of Object.entries(this._posItems)) {
            item.setOrnament(pos === key
                ? PopupMenu.Ornament.CHECK
                : PopupMenu.Ornament.NONE);
        }
    }

    _moveTo(key) {
        const s = readJson(SETTINGS_FILE) ?? {};
        s.position = key;
        writeJson(SETTINGS_FILE, s);
        const cfg = positionOf(s);
        this._ext.reposition(cfg.section, cfg.index);
        this._refreshPosition();
    }

    _autonomyEnabled() {
        return Core.autonomyEnabledFromYaml(readText(HARNESS_AUTONOMY_FILE) ?? '');
    }

    _setAutonomyEnabled(on) {
        const text = readText(HARNESS_AUTONOMY_FILE) ?? '';
        const updated = Core.withAutonomyEnabled(text, !!on);
        if (!writeText(HARNESS_AUTONOMY_FILE, updated)) {
            this._syncSwitch(this._autonomyItem, this._autonomyEnabled());
            return;
        }
        appendLog(`auto-evolve harness ${on ? 'attivato' : 'disattivato'}`);
    }

    _setOpt(key, value) {
        const s = readJson(SETTINGS_FILE) ?? {};
        s[key] = !!value;
        writeJson(SETTINGS_FILE, s);
        this._settings[key] = !!value;
        if (key === 'startWithSession') this._syncAutostart(!!value);
    }

    // Same meaning as the Windows Startup shortcut: presence of the .desktop
    // file starts the listener with the session.
    _syncAutostart(on) {
        try {
            if (!on) {
                Gio.File.new_for_path(AUTOSTART_FILE).delete(null);
                appendLog('autostart disattivato');
                return;
            }
            const listener = shellQuote(this._ext.path + '/listener/opencode-tray-listener.py');
            writeText(AUTOSTART_FILE, [
                '[Desktop Entry]',
                'Type=Application',
                'Name=OpenCode Tray',
                `Exec=bash -c "python3 ${listener} &"`,
                'Hidden=false',
                'X-GNOME-Autostart-enabled=true',
                '',
            ].join('\n'));
            appendLog('autostart attivato');
        } catch (e) {
            logError('autostart', e);
        }
    }

    _saveTotals() {
        const json = this._model.toTotalsJSON();
        const text = JSON.stringify(json);
        if (text === this._savedTotals) return;
        this._savedTotals = text;
        writeJson(TOTALS_FILE, json);
    }

    _onReset() {
        this._model.resetCosts();
        writeJson(BASE_FILE, this._model.toBasesJSON());
        this._saveTotals();
        appendLog('conteggio costi azzerato');
        this._refreshMenu();
    }

    _onInfo() {
        const report = this._model.buildReport(Date.now());
        writeText(REPORT_FILE, report);
        try {
            const win = shellQuote(this._ext.path + '/cost-info-window.py');
            GLib.spawn_command_line_async(`python3 ${win} ${shellQuote(REPORT_FILE)}`);
        } catch (e) {
            logError('apertura finestra costi', e);
        }
    }

    _poll() {
        this._settings = Core.parseSettings(readJson(SETTINGS_FILE) || {});
        const st = readStateFile();
        if (st) {
            const d = Core.readStatePayload(st.data);
            // The file stays on disk after opencode closes: only fresh
            // payloads refresh the session last-seen, otherwise the icon
            // would never time out (the Windows server just stops sending).
            const ts = d.ts || st.mtime;
            const fresh = ts === 0 ||
                (Date.now() - ts) <= this._settings.heartbeatTimeoutSec * 1000;
            if (fresh) {
                // every heartbeat is applied: it refreshes the session
                // last-seen even when the cumulative values did not change
                const changed = this._model.applyUpdate(d, Date.now());
                if (changed) this._saveTotals();
            }
        }

        const agg = this._model.recompute(
            Date.now(), this._settings.heartbeatTimeoutSec);
        this._applyAggregate(agg.state, agg.reason);
        this._refreshMenu();
    }

    _applyAggregate(state, reason) {
        if (state === this._state) {
            this._reason = reason;
            return;
        }
        const previous = this._state;
        this._state = state;
        this._reason = reason;
        this._applyState();
        appendLog(`stato -> ${state}${reason ? ` (${reason})` : ''}`);
        if (state === 'attention' && previous !== 'attention')
            this._alert(reason);
    }

    _alert(reason) {
        if (this._settings.balloon) {
            try {
                Main.notify('opencode - attenzione', Core.alertText(reason));
            } catch (e) {
                logError('notifica', e);
            }
        }
        if (this._settings.sound) {
            try {
                GLib.spawn_command_line_async('canberra-gtk-play -i dialog-warning');
            } catch (_e) {
                // canberra assente: fallback intenzionale a paplay
                try {
                    GLib.spawn_command_line_async(
                        'paplay /usr/share/sounds/freedesktop/stereo/dialog-warning.oga');
                } catch (e2) {
                    logError('suono di avviso', e2);
                }
            }
        }
        // flash intentionally not implemented: fixed colour on GNOME.
    }

    _applyState() {
        let file = 'icon-idle';
        if (this._state === 'quota') file = 'icon-quota';
        else if (this._state === 'working') file = 'icon-working';
        else if (this._state === 'attention') file = 'icon-attention';

        this._icon.gicon = Gio.icon_new_for_string(
            `${this._ext.path}/assets/${file}.svg`);
        this._icon.opacity = 255;
    }

    _syncSwitch(item, value) {
        if (item.state === value) return;
        // older GNOME versions may not expose setToggleState
        if (typeof item.setToggleState === 'function') item.setToggleState(value);
        else item.state = value;
    }

    _refreshMenu() {
        // like Windows RefreshMenu: the switches follow the settings file
        this._syncSwitch(this._balloonItem, this._settings.balloon);
        this._syncSwitch(this._soundItem, this._settings.sound);
        this._syncSwitch(this._flashItem, this._settings.flash);
        this._syncSwitch(this._autostartItem, this._settings.startWithSession);
        this._syncSwitch(this._autonomyItem, this._autonomyEnabled());

        const live = this._model.liveCount();
        this._statusItem.label.text =
            `stato: ${Core.stateLabel(this._state)} - ${live} istanze opencode`;
        this._costItem.label.text =
            `opencode: ca. ${Core.money(this._model.displayCost())}`;
        this._timeItem.label.text = Core.timingLabel(this._model.timing);

        const list = this._model.instanceList();
        this._projectsItem.label.text = `Istanze opencode (${list.length})`;
        this._projectsItem.menu.removeAll();

        if (list.length === 0) {
            this._projectsItem.menu.addMenuItem(
                new PopupMenu.PopupMenuItem(
                    'nessuna istanza opencode attiva', {reactive: false}));
            return;
        }
        for (const inst of list) {
            this._projectsItem.menu.addMenuItem(
                new PopupMenu.PopupMenuItem(
                    this._model.instanceLabel(inst), {reactive: false}));
        }
    }

    destroy() {
        if (this._pollId) {
            GLib.source_remove(this._pollId);
            this._pollId = 0;
        }
        super.destroy();
    }
});

export default class OpencodeTrayExtension extends Extension {
    enable() {
        this._indicator = new Indicator(this);
        const cfg = positionOf(readJson(SETTINGS_FILE));
        Main.panel.addToStatusArea(
            'opencode-tray', this._indicator, cfg.index, cfg.section);
    }

    // Moves the indicator while the shell is running (no logout needed).
    reposition(section, index) {
        const actor = this._indicator;
        if (!actor) return;

        const panel = Main.panel;
        const boxes = {
            left: panel._leftBox,
            center: panel._centerBox,
            right: panel._rightBox,
        };
        const box = boxes[section] ?? panel._rightBox;
        if (!box) return;

        const parent = actor.get_parent();
        if (parent) parent.remove_child(actor);

        const n = box.get_n_children();
        const i = Math.max(0, Math.min(index, n));
        box.insert_child_at_index(actor, i);
    }

    disable() {
        if (this._indicator) {
            this._indicator.destroy();
            this._indicator = null;
        }
    }
}
