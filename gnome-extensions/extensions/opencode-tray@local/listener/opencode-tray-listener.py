#!/usr/bin/env python3
"""
Listener bridge for opencode-tray on Linux.

Listens on 127.0.0.1:47110 (or OPENCODE_TRAY_PORT) to POSTs from plugin
opencode-tray.js and writes the payload, atomically, to
/tmp/opencode-tray-state.json (or OPENCODE_TRAY_STATE_FILE).

This is the Linux equivalent of StateServer in src/OpencodeTray.cs:
it does not interpret the data, it only validates it and hands it over.

Osservabilità: ogni eccezione imprevista viene stampata su stderr con lo
stack trace completo (lo stack la lancia: python3 listener ... 2> log).
"""
import json
import os
import sys
import time
import traceback
import http.server
import socketserver

PORT = int(os.getenv("OPENCODE_TRAY_PORT", "47110"))
# State file: /tmp by default; overridable so tests can use a temp folder
# (and so the same listener can run on non-Linux systems).
OUT = os.getenv("OPENCODE_TRAY_STATE_FILE", "/tmp/opencode-tray-state.json")
MAX_BODY = 8 * 1024 * 1024
# Meta-Harness autonomy switch, shared with harness-evolver (Phase 0) and the
# GNOME tray toggle: the `enabled:` key of this YAML file. The listener binds
# localhost only, so POST /harness-autonomy is a local-only control channel
# (e.g. for the Windows tray); the GNOME extension writes the file directly.
AUTONOMY_FILE = os.path.expanduser(os.getenv(
    "OPENCODE_HARNESS_AUTONOMY_FILE",
    "~/.local/share/opencode/harness/autonomy.yaml"))
AUTONOMY_PATH = "/harness-autonomy"


def autonomy_enabled_from_yaml(text):
    """enabled: false/no/off/0 -> False; anything else (or absent) -> True."""
    for line in (text or "").splitlines():
        stripped = line.strip()
        if stripped.startswith("enabled:"):
            value = stripped.split(":", 1)[1].split("#", 1)[0].strip().lower()
            return value not in ("false", "no", "off", "0")
    return True


def with_autonomy_enabled(text, on):
    """Return `text` with the top-level enabled: key set to on/off.

    Replaces the first existing key in place; otherwise inserts it after
    `version:` (or creates a minimal `version: 1` header on an empty file).
    Mirrors withAutonomyEnabled in lib/core.js.
    """
    value = "true" if on else "false"
    lines = (text or "").split("\n")
    version_at = -1
    for i, line in enumerate(lines):
        stripped = line.strip()
        if stripped.startswith("enabled:"):
            indent = line[:len(line) - len(line.lstrip())]
            lines[i] = "%senabled: %s" % (indent, value)
            return "\n".join(lines).rstrip("\n") + "\n"
        if version_at < 0 and stripped.startswith("version:"):
            version_at = i
    if version_at >= 0:
        lines.insert(version_at + 1, "enabled: " + value)
    elif not (text or "").strip():
        lines = ["version: 1", "enabled: " + value, ""]
    else:
        lines.insert(0, "enabled: " + value)
    return "\n".join(lines).rstrip("\n") + "\n"


def log_error(scope, exc):
    """Errore imprevisto: stderr con stack trace completo (mai il payload)."""
    print("ERRORE %s: %s" % (scope, exc), file=sys.stderr)
    traceback.print_exception(type(exc), exc, exc.__traceback__, file=sys.stderr)
    sys.stderr.flush()


class ReusableTCPServer(socketserver.ThreadingTCPServer):
    allow_reuse_address = True
    daemon_threads = True


class Handler(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, fmt, *args):
        # quiet by default: the plugin ignores the answer anyway
        pass

    def _reply(self, code, text):
        body = text.encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "text/plain; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Connection", "close")
        self.end_headers()
        self.wfile.write(body)

    def do_POST(self):
        try:
            length = int(self.headers.get("Content-Length", 0))
        except ValueError:
            self._reply(400, "invalid content-length")
            return
        if length < 0 or length > MAX_BODY:
            self._reply(413, "payload too large")
            return

        body = self.rfile.read(length) if length > 0 else b"{}"
        try:
            data = json.loads(body)
        except Exception as e:
            self._reply(400, "invalid json: " + str(e))
            return
        if not isinstance(data, dict):
            self._reply(400, "payload must be a json object")
            return
        if self.path.split("?", 1)[0] == AUTONOMY_PATH:
            self._handle_autonomy(data)
            return
        if not data.get("state"):
            # same check as the Windows StateServer ("stato vuoto")
            self._reply(400, "missing state")
            return

        # Server receive time: used by the extension as a heartbeat when the
        # sender did not provide its own "ts".
        data.setdefault("receivedAt", int(time.time() * 1000))

        try:
            out_dir = os.path.dirname(OUT)
            if out_dir:
                os.makedirs(out_dir, exist_ok=True)
            tmp = OUT + ".tmp"
            with open(tmp, "w", encoding="utf-8") as f:
                f.write(json.dumps(data, ensure_ascii=False))
                f.flush()
                os.fsync(f.fileno())
            # os.replace is atomic and also works when OUT already exists
            # (os.rename fails on Windows in that case)
            os.replace(tmp, OUT)
        except Exception as e:
            self._reply(500, "write failed: " + str(e))
            log_error("scrittura stato " + OUT, e)
            return

        self._reply(200, '{"ok":true}')

    def _handle_autonomy(self, data):
        # POST /harness-autonomy {"enabled": true|false}: set the switch that
        # harness-evolver Phase 0 honours. Local tray apps only (127.0.0.1).
        enabled = data.get("enabled")
        if not isinstance(enabled, bool):
            self._reply(400, "enabled must be a boolean")
            return
        try:
            try:
                with open(AUTONOMY_FILE, encoding="utf-8") as f:
                    text = f.read()
            except FileNotFoundError:
                text = ""
            updated = with_autonomy_enabled(text, enabled)
            out_dir = os.path.dirname(AUTONOMY_FILE)
            if out_dir:
                os.makedirs(out_dir, exist_ok=True)
            tmp = AUTONOMY_FILE + ".tmp"
            with open(tmp, "w", encoding="utf-8") as f:
                f.write(updated)
                f.flush()
                os.fsync(f.fileno())
            os.replace(tmp, AUTONOMY_FILE)
        except Exception as e:
            self._reply(500, "autonomy write failed: " + str(e))
            log_error("scrittura autonomy " + AUTONOMY_FILE, e)
            return
        self._reply(200, json.dumps({"ok": True, "enabled": enabled}))

    def do_GET(self):
        if self.path.split("?", 1)[0] == AUTONOMY_PATH:
            try:
                with open(AUTONOMY_FILE, encoding="utf-8") as f:
                    text = f.read()
            except Exception:
                text = ""
            self._reply(200, json.dumps(
                {"enabled": autonomy_enabled_from_yaml(text)}))
            return
        # For debug / verify (the Windows server only answers "ok")
        try:
            with open(OUT, encoding="utf-8") as f:
                text = f.read()
        except FileNotFoundError:
            text = "{}"  # nessun payload ancora ricevuto: non è un errore
        except Exception as e:
            log_error("lettura stato " + OUT, e)
            text = "{}"
        self._reply(200, text)


def main():
    with ReusableTCPServer(("127.0.0.1", PORT), Handler) as httpd:
        print(f"opencode-tray-listener: 127.0.0.1:{PORT} -> {OUT}", file=sys.stderr)
        try:
            httpd.serve_forever()
        except KeyboardInterrupt:
            pass


if __name__ == "__main__":
    main()
