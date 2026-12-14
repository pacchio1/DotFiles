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

    def do_GET(self):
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
