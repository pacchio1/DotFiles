/* opencode-tray - GNOME port: pure-JS model shared with the Windows tray.
 *
 * This file is a faithful port of the aggregation logic in
 * src/OpencodeTray.cs (ModelStat, SessionStat, Instance, TrayApp). It has no
 * GNOME imports on purpose, so `node --test tests/` can exercise it on any
 * platform and both UIs can be compared on the same fixtures.
 *
 * Protocol (same as Windows):
 *   plugin -> POST 127.0.0.1:47110
 *   { state, reason, cost, models, sessions, timing, pid, project, cwd, ts }
 *   sessions: one line per session
 *     sid|project|cwd|state|reason|activity|cost24h|cost7d|firstAt|models
 *   models: comma separated
 *     provider|model|pricedAs|input|output|reasoning|cacheRead|cacheWrite|cost
 */

export const REPORT_WIDTH = 74;

// Same fallback table as OpencodeTray.cs / plugin ESTIMATED_RATES.
// Values are $ per 1M tokens: input, output, cacheRead, cacheWrite.
export const ESTIMATE_RATES = {
  "iceman-free": [0.15, 0.6, 0.015, 0.15],
};

export const DEFAULT_SETTINGS = Object.freeze({
  port: 47110,
  balloon: false,
  sound: false,
  flash: false,
  heartbeatTimeoutSec: 25,
  startWithSession: false,
  position: "right",
});

export const SEVERITY = Object.freeze({
  idle: 0,
  working: 1,
  attention: 2,
  quota: 3,
});

// ---------------------------------------------------------------- states

export function normalizeState(value) {
  const s = String(value ?? "idle").toLowerCase();
  return s in SEVERITY ? s : "idle";
}

export function severity(state) {
  return SEVERITY[normalizeState(state)] ?? 0;
}

// Long label used in the status line (same wording as Windows StateLabel).
export function stateLabel(state) {
  const s = normalizeState(state);
  if (s === "quota") return "rossa, crediti esauriti";
  if (s === "working") return "verde, sta lavorando";
  if (s === "attention") return "gialla, in attesa";
  return "nera, inattivo";
}

// Short label used in the instance list (Windows StateLabelShort).
export function stateLabelShort(state) {
  const s = normalizeState(state);
  if (s === "quota") return "crediti esauriti";
  if (s === "working") return "sta lavorando";
  if (s === "attention") return "in attesa";
  return "inattivo";
}

// ------------------------------------------------------- harness autonomy
//
// The tray toggle for the Meta-Harness auto-evolution lives in the single
// `enabled:` key of ~/.local/share/opencode/harness/autonomy.yaml, the same
// file harness-evolver reads at Phase 0. Pure text functions so both the
// bare default (no file / no key -> on) and the update rule stay testable
// without GNOME or the filesystem.
export function autonomyEnabledFromYaml(text) {
  for (const line of String(text ?? "").split(/\r?\n/)) {
    const m = line.match(/^\s*enabled\s*:\s*(\S+)\s*(?:#.*)?$/i);
    if (m) return !/^(false|no|off|0)$/i.test(m[1]);
  }
  return true;
}

export function withAutonomyEnabled(text, on) {
  const value = on ? "true" : "false";
  const src = String(text ?? "");
  const lines = src.split(/\r?\n/);
  let versionAt = -1;
  for (let i = 0; i < lines.length; i++) {
    if (/^\s*enabled\s*:/i.test(lines[i])) {
      lines[i] = lines[i].replace(/^(\s*enabled\s*:)\s*\S+/, `$1 ${value}`);
      return lines.join("\n").replace(/\n*$/, "\n");
    }
    if (versionAt < 0 && /^\s*version\s*:/.test(lines[i])) versionAt = i;
  }
  const insertAt = versionAt >= 0 ? versionAt + 1 : 0;
  if (insertAt === 0 && lines.length === 1 && lines[0] === "") lines.pop();
  lines.splice(insertAt, 0, `enabled: ${value}`);
  if (versionAt < 0 && src.trim() === "") lines.unshift("version: 1");
  return lines.join("\n").replace(/\n*$/, "\n");
}

// ---------------------------------------------------------------- numbers

function toLong(value) {
  const n = Number(value);
  if (!Number.isFinite(n)) return 0;
  return Math.trunc(n);
}

function toDouble(value) {
  const n = Number(value);
  return Number.isFinite(n) ? n : 0;
}

// ---------------------------------------------------------------- models

export function newModel(provider = "", model = "", pricedAs = "") {
  return {
    provider,
    model,
    pricedAs,
    input: 0,
    output: 0,
    reasoning: 0,
    cacheRead: 0,
    cacheWrite: 0,
    cost: 0,
    absolute: false,
  };
}

export function modelKey(m) {
  return `${m?.provider ?? ""}/${m?.model ?? ""}`;
}

export function cloneModel(m) {
  return m ? { ...m } : null;
}

export function addModel(target, delta) {
  if (!target || !delta) return target;
  target.input += delta.input || 0;
  target.output += delta.output || 0;
  target.reasoning += delta.reasoning || 0;
  target.cacheRead += delta.cacheRead || 0;
  target.cacheWrite += delta.cacheWrite || 0;
  target.cost += delta.cost || 0;
  return target;
}

// Difference between the cumulative value received now and the previous one.
// If a counter decreased (plugin restarted) everything counts as new, so the
// total never goes backwards (Windows ModelStat.Delta).
export function deltaModel(cur, last) {
  if (!last) return { ...cloneModel(cur), absolute: false };
  const reset =
    cur.cost < last.cost - 1e-9 ||
    cur.input < last.input ||
    cur.output < last.output ||
    cur.reasoning < last.reasoning ||
    cur.cacheRead < last.cacheRead ||
    cur.cacheWrite < last.cacheWrite;
  if (reset) return { ...cloneModel(cur), absolute: true };
  return {
    provider: cur.provider,
    model: cur.model,
    pricedAs: cur.pricedAs,
    input: cur.input - last.input,
    output: cur.output - last.output,
    reasoning: cur.reasoning - last.reasoning,
    cacheRead: cur.cacheRead - last.cacheRead,
    cacheWrite: cur.cacheWrite - last.cacheWrite,
    cost: cur.cost - last.cost,
    absolute: false,
  };
}

export function hasEstimate(model) {
  return !!model && Object.prototype.hasOwnProperty.call(ESTIMATE_RATES, model);
}

// Cost actually shown: the received one, or the token estimate when the model
// has no price list entry (Windows ModelStat.EffectiveCost).
export function effectiveCost(m) {
  if (!m) return 0;
  if (m.cost > 0) return m.cost;
  const r = ESTIMATE_RATES[m.model ?? ""];
  if (!r) return 0;
  const input = m.input || 0;
  const output = (m.output || 0) + (m.reasoning || 0);
  const cacheRead = m.cacheRead || 0;
  const cacheWrite = m.cacheWrite || 0;
  return (input * r[0] + output * r[1] + cacheRead * r[2] + cacheWrite * r[3]) / 1e6;
}

// ---------------------------------------------------------------- parsing

// "provider|model|pricedAs|input|output|reasoning|cacheRead|cacheWrite|cost"
// Records separated by ",". Malformed records are skipped, as in ParseModels.
export function parseModels(line) {
  const out = new Map();
  if (!line) return out;
  for (const rec of String(line).split(",")) {
    if (!rec) continue;
    const f = rec.split("|");
    if (f.length !== 9) continue;
    try {
      const m = newModel(f[0], f[1], f[2]);
      m.input = parseLongOrThrow(f[3]);
      m.output = parseLongOrThrow(f[4]);
      m.reasoning = parseLongOrThrow(f[5]);
      m.cacheRead = parseLongOrThrow(f[6]);
      m.cacheWrite = parseLongOrThrow(f[7]);
      m.cost = parseDoubleOrThrow(f[8]);
      out.set(modelKey(m), m);
    } catch {
      // skip malformed record
    }
  }
  return out;
}

function parseLongOrThrow(value) {
  const s = String(value).trim();
  if (!/^[+-]?\d+$/.test(s)) throw new Error("not a long");
  return Number.parseInt(s, 10);
}

function parseDoubleOrThrow(value) {
  const s = String(value).trim();
  if (!/^[+-]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?$/.test(s)) throw new Error("not a double");
  return Number.parseFloat(s);
}

// Splits with a maximum number of fields (C# string.Split(..., 10)).
function splitLimit(text, sep, limit) {
  const out = [];
  let rest = text;
  while (out.length < limit - 1) {
    const at = rest.indexOf(sep);
    if (at < 0) break;
    out.push(rest.slice(0, at));
    rest = rest.slice(at + 1);
  }
  out.push(rest);
  return out;
}

// One session record:
// sid|project|cwd|state|reason|activity|cost24h|cost7d|firstAt|models
export function parseSessions(raw) {
  const out = [];
  if (Array.isArray(raw)) {
    // tolerated shape: the listener may be fed an already-structured array
    for (const s of raw) {
      if (!s || typeof s !== "object") continue;
      out.push({
        sid: String(s.id ?? s.sid ?? ""),
        project: String(s.project ?? ""),
        path: String(s.cwd ?? s.path ?? ""),
        state: normalizeState(s.state),
        reason: String(s.reason ?? ""),
        activity: String(s.activity ?? ""),
        cost24h: toDouble(s.cost24h),
        cost7d: toDouble(s.cost7d),
        firstAt: toLong(s.firstAt),
        models: new Map(Object.entries(s.models ?? {})),
      });
    }
    return out;
  }
  if (!raw) return out;
  for (const line of String(raw).split("\n")) {
    if (!line.trim()) continue;
    const f = splitLimit(line, "|", 10);
    if (f.length < 9) continue;
    out.push({
      sid: f[0],
      project: f[1],
      path: f[2],
      state: normalizeState(f[3]),
      reason: f[4],
      activity: f[5],
      cost24h: toDouble(f[6]),
      cost7d: toDouble(f[7]),
      firstAt: toLong(f[8]),
      models: parseModels(f.length > 9 ? f[9] : ""),
    });
  }
  return out;
}

export function baseName(path) {
  const parts = String(path ?? "").split(/[\\/]/).filter((p) => p.length > 0);
  return parts.length > 0 ? parts[parts.length - 1] : String(path ?? "");
}

// A session in the home folder (or in "/") is not a project: opencode can
// report the launch folder there, but showing "username" as an instance is
// wrong. Sub-folders of home are real projects and stay.
export function isRootOrHome(dir, homeDir = "") {
  const s = String(dir ?? "").trim().replace(/[\\/]+$/, "");
  if (!s) return true;
  if (s === "/" || /^[A-Za-z]:$/.test(s)) return true;
  const home = String(homeDir ?? "").trim().replace(/[\\/]+$/, "");
  if (!home) return false;
  return s === home;
}

export function instanceKey(path, project) {
  let key = path || project;
  if (!key) key = "?";
  return key.toLowerCase();
}

// ---------------------------------------------------------------- settings

export function parseSettings(raw) {
  const s = { ...DEFAULT_SETTINGS };
  if (!raw || typeof raw !== "object") return s;
  const port = Number(raw.port);
  if (Number.isInteger(port) && port > 0 && port < 65536) s.port = port;
  s.balloon = raw.balloon === true;
  s.sound = raw.sound === true;
  s.flash = raw.flash === true;
  const hb = Number(raw.heartbeatTimeoutSec);
  if (Number.isFinite(hb) && hb >= 5) s.heartbeatTimeoutSec = Math.trunc(hb);
  // Linux installer historically wrote startWithSession; accept the
  // Windows name too so one settings file works on both sides.
  s.startWithSession = raw.startWithSession === true || raw.startWithWindows === true;
  if (["left", "center", "right"].includes(raw.position)) s.position = raw.position;
  return s;
}

// ---------------------------------------------------------------- formatting

export function money(v) {
  const n = Number(v) || 0;
  const a = Math.abs(n);
  if (a < 1e-9) return "0.00 $";
  if (a < 0.01) return n.toFixed(4) + " $";
  if (a < 1) return n.toFixed(3) + " $";
  if (a < 100) return n.toFixed(2) + " $";
  return n.toFixed(0) + " $";
}

export function pad(text, width, right = false) {
  let t = text == null ? "" : String(text);
  if (t.length > width) t = t.slice(0, Math.max(1, width - 1)) + "~";
  return right ? t.padStart(width) : t.padEnd(width);
}

export function tok(v) {
  const n = Math.trunc(Number(v) || 0);
  const sign = n < 0 ? "-" : "";
  return sign + String(Math.abs(n)).replace(/\B(?=(\d{3})+(?!\d))/g, ",");
}

// Math.Round in C# rounds midpoints to the nearest even integer; JS
// Math.round rounds .5 up. Keep the Windows result (e.g. 62.5 -> 62).
function roundHalfEven(value) {
  const floor = Math.floor(value);
  const diff = value - floor;
  if (diff > 0.5) return floor + 1;
  if (diff < 0.5) return floor;
  return floor % 2 === 0 ? floor : floor + 1;
}

// Percentage of one bucket over the three timings.
export function pct(part, total) {
  if (total <= 0 || part <= 0) return "0%";
  const rounded = roundHalfEven((100 * part) / total);
  return rounded > 0 ? `${rounded}%` : "<1%";
}

// "thinkingMs|commandMs|editMs" -> percentages line.
export function timingLabel(raw) {
  const p = String(raw ?? "").split("|");
  const v = [Number(p[0]) || 0, Number(p[1]) || 0, Number(p[2]) || 0];
  const total = v[0] + v[1] + v[2];
  return `tempo: thinking ${pct(v[0], total)} - comando ${pct(v[1], total)} - edit ${pct(v[2], total)}`;
}

export function alertText(reason) {
  return reason ? `${reason}.` : "opencode ha finito e sta aspettando una tua risposta.";
}

// ---------------------------------------------------------------- model

function newSession(sid) {
  return {
    sid,
    project: "",
    path: "",
    activity: "",
    reason: "",
    state: "idle",
    lastSeen: 0,
    firstAt: 0,
    cost24h: 0,
    cost7d: 0,
    live: false,
    models: new Map(),
    last: new Map(),
    totals: new Map(),
  };
}

function newInstance(path, name) {
  return {
    path,
    name,
    lastSeen: 0,
    live: false,
    state: "idle",
    reason: "",
    activity: "",
    sessions: new Map(),
    totals: new Map(),
    base: new Map(),
  };
}

function accumulate(inst, key, delta) {
  let t = inst.totals.get(key);
  if (!t) {
    t = newModel(delta.provider, delta.model, delta.pricedAs);
    inst.totals.set(key, t);
  }
  if (delta.absolute) {
    t.input = delta.input;
    t.output = delta.output;
    t.reasoning = delta.reasoning;
    t.cacheRead = delta.cacheRead;
    t.cacheWrite = delta.cacheWrite;
    t.cost = delta.cost;
    t.pricedAs = delta.pricedAs;
    return;
  }
  addModel(t, delta);
}

function displayLong(inst, key, field) {
  const t = inst.totals.get(key);
  if (!t) return 0;
  const b = inst.base.get(key);
  const baseVal = b ? b[field] || 0 : 0;
  const v = t[field] || 0;
  return Math.max(0, v - baseVal);
}

function instCostFor(inst, key) {
  const m = inst.totals.get(key);
  if (!m) return 0;
  const b = inst.base.get(key);
  const v = effectiveCost(m) - (b ? effectiveCost(b) : 0);
  return v > 0 ? v : 0;
}

function instanceDisplayCost(inst) {
  let sum = 0;
  for (const [key, total] of inst.totals) {
    const base = inst.base.get(key);
    const v = effectiveCost(total) - (base ? effectiveCost(base) : 0);
    if (v > 0) sum += v;
  }
  return sum;
}

function plainModel(m) {
  return {
    provider: m.provider,
    model: m.model,
    pricedAs: m.pricedAs,
    input: m.input,
    output: m.output,
    reasoning: m.reasoning,
    cacheRead: m.cacheRead,
    cacheWrite: m.cacheWrite,
    cost: m.cost,
  };
}

function fromPlainModel(o) {
  const m = newModel(o.provider, o.model, o.pricedAs);
  m.input = toLong(o.input);
  m.output = toLong(o.output);
  m.reasoning = toLong(o.reasoning);
  m.cacheRead = toLong(o.cacheRead);
  m.cacheWrite = toLong(o.cacheWrite);
  m.cost = toDouble(o.cost);
  return m;
}

export class TrayModel {
  constructor(options = {}) {
    this.homeDir = String(options.homeDir ?? "");
    this.instances = new Map();
    this.lastStore = new Map();
    this.baseStore = new Map();
    this.timing = "";
    this.resetAt = 0;
  }

  clear() {
    this.instances.clear();
    this.lastStore.clear();
    this.baseStore.clear();
    this.timing = "";
    this.resetAt = 0;
  }

  // Applies one payload received from the plugin/listener. Returns true when
  // something new was accounted (useful to decide whether to persist).
  applyUpdate(update, nowMs) {
    const u = update || {};
    let changed = false;
    for (const su of parseSessions(u.sessions)) {
      let path = su.path || "";
      let project = su.project || "";
      if (!project && path) project = baseName(path);
      // A session without a known project folder would create phantom
      // instances (home, "?"): skip it, exactly like the Windows tray.
      if (!project) continue;
      // opencode started from the home folder reports that folder as the
      // session directory: it is the user, not a project.
      if (path && isRootOrHome(path, this.homeDir)) continue;
      if (!path && this.homeDir && baseName(this.homeDir) === project) continue;

      const key = instanceKey(path, project);
      let inst = this.instances.get(key);
      if (!inst) {
        inst = newInstance(path, project);
        this.instances.set(key, inst);
        const saved = this.baseStore.get(key);
        if (saved) for (const [mk, b] of saved) inst.base.set(mk, cloneModel(b));
        changed = true;
      }
      if (project) inst.name = project;
      if (path) inst.path = path;

      let sess = inst.sessions.get(su.sid);
      if (!sess) {
        sess = newSession(su.sid);
        const savedLast = this.lastStore.get(su.sid);
        if (savedLast) for (const [mk, m] of savedLast) sess.last.set(mk, cloneModel(m));
        inst.sessions.set(su.sid, sess);
        changed = true;
      }
      sess.project = project;
      sess.path = path;
      sess.state = su.state;
      sess.reason = su.reason || "";
      sess.activity = su.activity || "";
      sess.lastSeen = nowMs;
      sess.live = true;
      sess.cost24h = su.cost24h;
      sess.cost7d = su.cost7d;
      if (su.firstAt > 0) sess.firstAt = su.firstAt;

      for (const [mk, cur] of su.models) {
        const last = sess.last.get(mk) || null;
        const delta = deltaModel(cur, last);
        sess.last.set(mk, cloneModel(cur));

        let storePer = this.lastStore.get(su.sid);
        if (!storePer) {
          storePer = new Map();
          this.lastStore.set(su.sid, storePer);
        }
        storePer.set(mk, cloneModel(cur));

        let tot = sess.totals.get(mk);
        if (!tot) {
          tot = newModel(cur.provider, cur.model, cur.pricedAs);
          sess.totals.set(mk, tot);
        }
        addModel(tot, delta);

        accumulate(inst, mk, delta);
        if (
          delta.absolute ||
          delta.input || delta.output || delta.reasoning ||
          delta.cacheRead || delta.cacheWrite || delta.cost
        ) {
          changed = true;
        }
      }

      inst.lastSeen = nowMs;
    }
    if (u.timing) this.timing = String(u.timing);
    return changed;
  }

  // Port of Recompute: a session is live until heartbeatTimeoutSec has passed
  // since the last payload that contained it. Returns the worst state.
  recompute(nowMs, heartbeatSec = DEFAULT_SETTINGS.heartbeatTimeoutSec) {
    const timeout = Math.max(1, Number(heartbeatSec) || 1) * 1000;
    let next = "idle";
    let reason = "";
    let bestSeen = -Infinity;

    for (const inst of this.instances.values()) {
      inst.live = false;
      inst.state = "idle";
      inst.reason = "";
      inst.activity = "";
      for (const sess of inst.sessions.values()) {
        const live = nowMs - sess.lastSeen <= timeout;
        sess.live = live;
        if (!live) continue;
        inst.live = true;
        if (inst.state === "idle" || severity(sess.state) > severity(inst.state)) {
          inst.state = sess.state;
          inst.reason = sess.reason;
          inst.activity = sess.activity;
        } else if (sess.state === inst.state && !inst.activity) {
          inst.activity = sess.activity;
        }
      }
    }

    for (const inst of this.instances.values()) {
      if (!inst.live) continue;
      if (severity(inst.state) > severity(next) || (inst.state === next && inst.lastSeen > bestSeen)) {
        if (severity(inst.state) > severity(next) || !reason) {
          reason = inst.reason || inst.activity;
        }
        next = inst.state;
        bestSeen = inst.lastSeen;
      }
    }
    return { state: next, reason };
  }

  displayCost() {
    let sum = 0;
    for (const inst of this.instances.values()) sum += instanceDisplayCost(inst);
    return sum;
  }

  liveCount() {
    let n = 0;
    for (const inst of this.instances.values()) if (inst.live) n++;
    return n;
  }

  // Instances shown in the menu: only open instances that are running (not
  // idle), most recent first. The per-project cost is intentionally not here:
  // it stays in the "Cost info" report.
  instanceList() {
    const list = [...this.instances.values()].filter((i) => i.live && i.state !== "idle");
    list.sort((a, b) => b.lastSeen - a.lastSeen);
    return list;
  }

  instanceLabel(inst) {
    const name = inst.name || "?";
    let detail = "";
    // per attesa/crediti esauriti conta il MOTIVO (chi fa la domanda), non
    // l'attivita' in corso: stessa regola della tray Windows
    const state = normalizeState(inst.state);
    if ((state === "attention" || state === "quota") && inst.reason) detail = ` (${inst.reason})`;
    else if (inst.activity) detail = ` (${inst.activity})`;
    else if (inst.reason) detail = ` (${inst.reason})`;
    let sessions = 0;
    for (const s of inst.sessions.values()) if (s.live) sessions++;
    const extra = sessions > 1 ? ` - ${sessions} sessioni` : "";
    return `${name} - ${stateLabelShort(inst.state)}${detail}${extra}`;
  }

  // "Reset cost count": the current totals become the baseline.
  resetCosts() {
    this.resetAt = Date.now();
    for (const [ikey, inst] of this.instances) {
      const base = new Map();
      for (const [key, m] of inst.totals) base.set(key, cloneModel(m));
      inst.base = base;
      // keep the store in sync too: a later instance (or a reload) uses it
      this.baseStore.set(ikey, new Map([...base].map(([k, v]) => [k, cloneModel(v)])));
    }
  }

  // ------------------------------------------------------------ report

  buildReport(nowMs = Date.now()) {
    const lines = [];
    const line = (text) => lines.push(text);
    const now = Number.isFinite(nowMs) ? nowMs : Date.now();
    const list = [...this.instances.values()].sort(
      (a, b) => instanceDisplayCost(b) - instanceDisplayCost(a)
    );

    line("STIMA COSTI OPENCODE");
    line("quanto pagherei se il modello non fosse gratis");
    line('prezzi di listino opencode; i modelli "free" sono valutati col');
    line("gemello a pagamento. Token openrouter esclusi.");
    line("");

    let total = 0;
    let total24 = 0;
    let total7 = 0;
    let firstAt = 0;
    let any = false;

    for (const inst of list) {
      const instCost = instanceDisplayCost(inst);
      if (!inst.live && instCost <= 0) continue;
      any = true;
      total += instCost;

      let live = 0;
      for (const s of inst.sessions.values()) {
        if (s.live) live++;
        total24 += s.cost24h;
        total7 += s.cost7d;
        if (s.firstAt > 0 && (firstAt === 0 || s.firstAt < firstAt)) firstAt = s.firstAt;
      }

      const name = inst.name || "?";
      let head = `== ${name}  [${stateLabelShort(inst.state)}]`;
      if (inst.activity) head += `: ${inst.activity}`;
      else if (inst.reason) head += `: ${inst.reason}`;
      if (live > 1) head += ` - ${live} sessioni`;
      else if (live === 0) head += " - chiusa";
      head += " " + "-".repeat(Math.max(1, REPORT_WIDTH - head.length));
      line(head);

      for (const [key, m] of inst.totals) {
        const c = instCostFor(inst, key);
        if (
          c <= 0 && m.input === 0 && m.output === 0 && m.reasoning === 0 &&
          m.cacheRead === 0 && m.cacheWrite === 0
        ) {
          continue;
        }
        let label = `${m.provider}/${m.model}`;
        if (m.pricedAs && m.pricedAs !== m.model) label += `  (prezzo di ${m.pricedAs})`;
        else if (hasEstimate(m.model)) label += "  (costo stimato)";
        line("   " + label);
        line("      " + pad("input", 18) + tok(displayLong(inst, key, "input")) + " tok");
        line("      " + pad("output", 18) + tok(displayLong(inst, key, "output")) + " tok");
        line("      " + pad("reasoning", 18) + tok(displayLong(inst, key, "reasoning")) + " tok");
        line("      " + pad("cache letta", 18) + tok(displayLong(inst, key, "cacheRead")) + " tok");
        line("      " + pad("cache scritta", 18) + tok(displayLong(inst, key, "cacheWrite")) + " tok");
        line("   " + pad("subtotale", 22) + pad(money(c), 14, true));
      }
      line("   " + pad("totale progetto", 22) + pad(money(instCost), 14, true));
      line("");
    }

    if (!any) line("Nessun dato: riavvia opencode per caricare il plugin aggiornato.");

    line("=".repeat(REPORT_WIDTH));
    line(pad("TOTALE STIMATO", 32) + pad(money(total), 14, true));
    line(pad("ultimi 24 ore", 32) + pad(money(total24), 14, true));
    line(pad("ultimi 7 giorni", 32) + pad(money(total7), 14, true));

    let days = 0;
    if (firstAt > 0) {
      days = (now - firstAt) / 86400000;
      if (days < 0) days = 0;
    }
    const enough = days >= 0.5;
    const daily = enough ? total / days : 0;
    const week = total7 > 0 ? total7 : daily * 7;
    const month = daily * 30;
    if (enough) {
      line(pad(`media giornaliera (${days.toFixed(1)} gg)`, 32) + pad(money(daily), 14, true));
      line(pad("proiezione settimanale", 32) + pad(money(week), 14, true));
      line(pad("proiezione mensile (30 gg)", 32) + pad(money(month), 14, true));
    } else {
      line(pad("media giornaliera", 32) + "n/d (serve almeno mezza giornata di dati)");
      line(pad("proiezione settimanale", 32) + pad(money(week), 14, true));
      line(pad("proiezione mensile (30 gg)", 32) + "n/d");
    }
    line("=".repeat(REPORT_WIDTH));
    return lines.join("\n");
  }

  // ------------------------------------------------------------ persistence

  toTotalsJSON() {
    const instances = {};
    for (const [key, inst] of this.instances) {
      const models = {};
      for (const [mk, m] of inst.totals) models[mk] = plainModel(m);
      instances[key] = { path: inst.path, name: inst.name, models };
    }
    const last = {};
    for (const [sid, per] of this.lastStore) {
      const models = {};
      for (const [mk, m] of per) models[mk] = plainModel(m);
      last[sid] = models;
    }
    return { version: 1, instances, last };
  }

  loadTotalsJSON(obj) {
    if (!obj || typeof obj !== "object") return;
    const instances = obj.instances || {};
    for (const [key, rec] of Object.entries(instances)) {
      // drop persisted phantom instances written by older plugin versions
      if (isRootOrHome(rec.path || key, this.homeDir)) continue;
      let inst = this.instances.get(key);
      if (!inst) {
        inst = newInstance(rec.path || key, rec.name || baseName(rec.path || key));
        this.instances.set(key, inst);
      }
      for (const [mk, m] of Object.entries(rec.models || {})) {
        inst.totals.set(mk, fromPlainModel(m));
      }
      const saved = this.baseStore.get(key);
      if (saved) for (const [mk, b] of saved) inst.base.set(mk, cloneModel(b));
    }
    for (const [sid, models] of Object.entries(obj.last || {})) {
      const per = new Map();
      for (const [mk, m] of Object.entries(models || {})) per.set(mk, fromPlainModel(m));
      this.lastStore.set(sid, per);
    }
  }

  toBasesJSON() {
    const instances = {};
    for (const [key, inst] of this.instances) {
      if (inst.base.size === 0) continue;
      const models = {};
      for (const [mk, m] of inst.base) models[mk] = plainModel(m);
      instances[key] = { models };
    }
    return { version: 1, resetAt: this.resetAt || 0, instances };
  }

  loadBasesJSON(obj) {
    if (!obj || typeof obj !== "object") return;
    this.resetAt = toLong(obj.resetAt);
    for (const [key, rec] of Object.entries(obj.instances || {})) {
      const base = new Map();
      for (const [mk, m] of Object.entries(rec.models || {})) base.set(mk, fromPlainModel(m));
      this.baseStore.set(key, base);
      const inst = this.instances.get(key);
      if (inst) for (const [mk, m] of base) inst.base.set(mk, cloneModel(m));
    }
  }
}

// Normalizes the JSON written by the listener. `state` is kept for the status
// line, while the icon state is recomputed from sessions (like Windows).
export function readStatePayload(data) {
  const d = data && typeof data === "object" ? data : {};
  return {
    state: normalizeState(d.state),
    reason: String(d.reason ?? ""),
    cost: toDouble(d.cost),
    models: String(d.models ?? ""),
    sessions: d.sessions,
    timing: String(d.timing ?? ""),
    pid: String(d.pid ?? ""),
    project: String(d.project ?? ""),
    cwd: String(d.cwd ?? ""),
    ts: toLong(d.ts) || toLong(d.receivedAt),
    receivedAt: toLong(d.receivedAt),
  };
}
