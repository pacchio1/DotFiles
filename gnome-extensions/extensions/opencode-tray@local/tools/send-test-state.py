#!/usr/bin/env python3
"""
Sends a fake plugin payload to the opencode-tray listener.

Linux equivalent of the Windows test flags:
    OpencodeTray.exe --test-attention | --test-working | --test-idle

Usage:
    python3 send-test-state.py attention
    python3 send-test-state.py quota --port 47110 --project demo

The payload has the same shape as the one sent by plugin/opencode-tray.js,
so it exercises the whole chain: listener -> state file -> extension.
"""
import argparse
import json
import os
import time
import urllib.request

STATES = ("idle", "working", "attention", "quota")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("state", choices=STATES, nargs="?", default="attention")
    ap.add_argument("--port", type=int,
                    default=int(os.getenv("OPENCODE_TRAY_PORT", "47110")))
    ap.add_argument("--project", default="opencode-tray-test")
    ap.add_argument("--cwd", default=os.getcwd())
    args = ap.parse_args()

    models = "opencode|minimax-m3|minimax-m3|1200|150|0|0|0|0.0030"
    sessions = "|".join([
        "ses_test", args.project, args.cwd, args.state,
        "prova di stato" if args.state == "attention" else "",
        "modello", "0.1", "0.3", "0", models,
    ])
    payload = {
        "state": args.state,
        "reason": "prova di stato" if args.state == "attention" else "",
        "cost": 0.003,
        "models": models,
        "sessions": sessions,
        "timing": "1000|200|100",
        "pid": "test",
        "project": args.project,
        "cwd": args.cwd,
        "ts": int(time.time() * 1000),
    }
    req = urllib.request.Request(
        "http://127.0.0.1:%d/state" % args.port,
        data=json.dumps(payload).encode("utf-8"),
        headers={"content-type": "application/json"},
    )
    try:
        with urllib.request.urlopen(req, timeout=3) as res:
            print(res.read().decode("utf-8"))
    except Exception as e:
        raise SystemExit("listener non raggiungibile su 127.0.0.1:%d: %s"
                         % (args.port, e))


if __name__ == "__main__":
    main()
