import { test } from "node:test";
import assert from "node:assert/strict";
import { interactionId, istanbulDay, isKind, makeCode, normalizeCode, normalizeName } from "../src/logic";

test("codes are six unambiguous characters", () => {
  const code = makeCode();
  assert.match(code, /^[A-HJ-NP-Z2-9]{6}$/);
  assert.equal(normalizeCode(code), code);
});

test("a typed code is cleaned up, a wrong one refused", () => {
  assert.equal(normalizeCode(" abc-def "), "ABCDEF");
  assert.equal(normalizeCode("ABCDE"), null);
  assert.equal(normalizeCode("ABCDE0"), null);
  assert.equal(normalizeCode(42), null);
});

test("names are trimmed and 1 to 24 characters", () => {
  assert.equal(normalizeName("  Sabah   Koyu "), "Sabah Koyu");
  assert.equal(normalizeName("   "), null);
  assert.equal(normalizeName("x".repeat(25)), null);
});

test("the day turns over at midnight in Istanbul, not UTC", () => {
  assert.equal(istanbulDay(new Date("2026-12-06T20:59:00Z")), "2026-12-06");
  assert.equal(istanbulDay(new Date("2026-12-06T21:01:00Z")), "2026-12-07");
});

test("only the three kinds exist, and each pair gets one document a day", () => {
  assert.ok(isKind("drop") && !isKind("message"));
  assert.equal(interactionId("2026-12-06", "drop", "a", "b"), "2026-12-06_drop_a_b");
});
