#!/usr/bin/env python3
"""Tests for the listener autonomy switch (POST/GET /harness-autonomy).

Run: python3 -m unittest discover -s <extension>/tests -v
Uses a temp autonomy file and an ephemeral localhost port: no GNOME, no
real home config is touched.
"""
import importlib.util
import json
import os
import sys
import tempfile
import threading
import unittest
import urllib.request
from pathlib import Path

HERE = Path(__file__).resolve().parent
LISTENER = HERE.parent / "listener" / "opencode-tray-listener.py"


def load_listener(autonomy_file, state_file):
    os.environ["OPENCODE_HARNESS_AUTONOMY_FILE"] = str(autonomy_file)
    os.environ["OPENCODE_TRAY_STATE_FILE"] = str(state_file)
    spec = importlib.util.spec_from_file_location("tray_listener", LISTENER)
    mod = importlib.util.module_from_spec(spec)
    sys.modules["tray_listener"] = mod
    spec.loader.exec_module(mod)
    return mod


class PureFunctionsTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.mod = load_listener(Path(self.tmp.name) / "autonomy.yaml",
                                 Path(self.tmp.name) / "state.json")

    def tearDown(self):
        self.tmp.cleanup()

    def test_default_on(self):
        self.assertTrue(self.mod.autonomy_enabled_from_yaml(""))
        self.assertTrue(self.mod.autonomy_enabled_from_yaml("version: 1\n"))

    def test_set_replaces_and_preserves(self):
        out = self.mod.with_autonomy_enabled(
            "version: 1\nenabled: true\nceiling: x\n", False)
        self.assertIn("enabled: false", out)
        self.assertIn("ceiling: x", out)
        self.assertFalse(self.mod.autonomy_enabled_from_yaml(out))

    def test_set_inserts_after_version(self):
        out = self.mod.with_autonomy_enabled("version: 1\nceiling: x\n", False)
        lines = out.split("\n")
        self.assertEqual(lines[:2], ["version: 1", "enabled: false"])

    def test_set_on_empty_creates_header(self):
        out = self.mod.with_autonomy_enabled("", True)
        self.assertIn("version: 1", out)
        self.assertTrue(self.mod.autonomy_enabled_from_yaml(out))


class HttpEndpointTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.autonomy = Path(self.tmp.name) / "autonomy.yaml"
        self.mod = load_listener(self.autonomy,
                                 Path(self.tmp.name) / "state.json")
        self.server = self.mod.ReusableTCPServer(
            ("127.0.0.1", 0), self.mod.Handler)
        self.port = self.server.server_address[1]
        self.thread = threading.Thread(target=self.server.serve_forever,
                                       daemon=True)
        self.thread.start()

    def tearDown(self):
        self.server.shutdown()
        self.server.server_close()
        self.tmp.cleanup()

    def _request(self, method, path, payload=None):
        data = None if payload is None else json.dumps(payload).encode()
        req = urllib.request.Request(
            f"http://127.0.0.1:{self.port}{path}", data=data, method=method)
        with urllib.request.urlopen(req, timeout=5) as resp:
            return resp.status, json.loads(resp.read().decode())

    def test_toggle_off_then_on_via_http(self):
        status, body = self._request(
            "POST", "/harness-autonomy", {"enabled": False})
        self.assertEqual(status, 200)
        self.assertEqual(body, {"ok": True, "enabled": False})
        self.assertFalse(self.mod.autonomy_enabled_from_yaml(
            self.autonomy.read_text(encoding="utf-8")))

        status, body = self._request("GET", "/harness-autonomy")
        self.assertEqual((status, body), (200, {"enabled": False}))

        status, body = self._request(
            "POST", "/harness-autonomy", {"enabled": True})
        self.assertEqual(body, {"ok": True, "enabled": True})

    def test_non_boolean_rejected(self):
        req = urllib.request.Request(
            f"http://127.0.0.1:{self.port}/harness-autonomy",
            data=b'{"enabled": "false"}', method="POST")
        with self.assertRaises(urllib.error.HTTPError) as ctx:
            urllib.request.urlopen(req, timeout=5)
        self.assertEqual(ctx.exception.code, 400)

    def test_state_endpoint_still_works(self):
        status, body = self._request(
            "POST", "/", {"state": "working", "pid": "1"})
        self.assertEqual(status, 200)
        self.assertTrue(body["ok"])


if __name__ == "__main__":
    unittest.main()
