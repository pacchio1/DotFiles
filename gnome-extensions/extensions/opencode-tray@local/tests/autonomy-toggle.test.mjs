// Pure-logic tests for the harness-autonomy tray toggle (lib/core.js).
// Run: node --test gnome-extensions/extensions/opencode-tray@local/tests/
import { test } from "node:test";
import assert from "node:assert/strict";
import {
  autonomyEnabledFromYaml,
  withAutonomyEnabled,
} from "../lib/core.js";

test("missing file or key means on (policy default)", () => {
  assert.equal(autonomyEnabledFromYaml(""), true);
  assert.equal(autonomyEnabledFromYaml(null), true);
  assert.equal(autonomyEnabledFromYaml("version: 1\nceiling: candidate-audit\n"), true);
});

test("enabled: false parses as off, true as on", () => {
  assert.equal(autonomyEnabledFromYaml("version: 1\nenabled: false\n"), false);
  assert.equal(autonomyEnabledFromYaml("enabled: true\n"), true);
  assert.equal(autonomyEnabledFromYaml("enabled: false # tray\n"), false);
});

test("toggle off replaces the existing value in place", () => {
  const out = withAutonomyEnabled("version: 1\nenabled: true\nceiling: x\n", false);
  assert.match(out, /^enabled: false$/m);
  assert.match(out, /^ceiling: x$/m);
  assert.equal(autonomyEnabledFromYaml(out), false);
});

test("toggle inserts after version: when the key is absent", () => {
  const out = withAutonomyEnabled("version: 1\nceiling: candidate-audit\n", false);
  assert.deepEqual(out.split("\n").slice(0, 2), ["version: 1", "enabled: false"]);
});

test("toggle on an empty file creates a minimal valid policy", () => {
  const out = withAutonomyEnabled("", true);
  assert.match(out, /^version: 1$/m);
  assert.equal(autonomyEnabledFromYaml(out), true);
});

test("roundtrip on -> off -> on", () => {
  let y = withAutonomyEnabled("version: 1\n", true);
  y = withAutonomyEnabled(y, false);
  assert.equal(autonomyEnabledFromYaml(y), false);
  y = withAutonomyEnabled(y, true);
  assert.equal(autonomyEnabledFromYaml(y), true);
});
