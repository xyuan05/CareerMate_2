import assert from "node:assert/strict";
import { describe, it } from "node:test";

import { cleanSecret, isUsableApiKey } from "../_shared/config.ts";

describe("OpenAI key secret", () => {
  it("removes spaces, quotes and invisible copy-paste characters", () => {
    assert.equal(cleanSecret("  sk-abc123\n"), "sk-abc123");
    assert.equal(cleanSecret('"sk-abc123"'), "sk-abc123");
    assert.equal(cleanSecret("“sk-abc123”"), "sk-abc123");
    assert.equal(cleanSecret("﻿sk-abc​123 "), "sk-abc123");
  });

  it("only accepts keys that can be sent in an HTTP header", () => {
    assert.ok(isUsableApiKey("sk-proj-AbC_123-xyz"));
    assert.ok(!isUsableApiKey("sk-abc–123")); // en dash
    assert.ok(!isUsableApiKey("sk abc"));
    assert.ok(!isUsableApiKey(""));
  });
});
