import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { encodeBase64 } from "@std/encoding/base64";

import { AppError } from "../_shared/errors.ts";
import { validatePhotoUpload } from "../_shared/validation.ts";

const jpeg = new Uint8Array([0xff, 0xd8, 0xff, 0xe0, ...new Array(200).fill(1)]);
const png = new Uint8Array([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, ...new Array(200).fill(1)]);
const webp = new Uint8Array([...new TextEncoder().encode("RIFF"), 0, 0, 0, 0, ...new TextEncoder().encode("WEBP"), ...new Array(200).fill(1)]);

function rejects(fn: () => unknown, reason: string) {
  assert.throws(fn, (e: unknown) => e instanceof AppError && e.reason === reason);
}

describe("validatePhotoUpload (profile photo)", () => {
  it("accepts JPEG, PNG and WebP whose bytes match the type", () => {
    assert.equal(validatePhotoUpload(encodeBase64(jpeg), "image/jpeg").extension, "jpg");
    assert.equal(validatePhotoUpload(encodeBase64(png), "image/png").extension, "png");
    assert.equal(validatePhotoUpload(encodeBase64(webp), "image/webp").extension, "webp");
  });

  it("rejects other types and files that are not really images", () => {
    rejects(() => validatePhotoUpload(encodeBase64(jpeg), "image/gif"), "invalid-photo-type");
    rejects(() => validatePhotoUpload(encodeBase64(png), "image/jpeg"), "invalid-photo-type");
    rejects(() => validatePhotoUpload(encodeBase64(new TextEncoder().encode("%PDF-1.7 hello")), "image/png"), "invalid-photo-type");
  });

  it("rejects empty and oversized photos", () => {
    rejects(() => validatePhotoUpload("", "image/jpeg"), "empty-file");
    const big = new Uint8Array(2 * 1024 * 1024 + 10);
    big.set([0xff, 0xd8, 0xff]);
    rejects(() => validatePhotoUpload(encodeBase64(big), "image/jpeg"), "file-too-large");
  });
});
