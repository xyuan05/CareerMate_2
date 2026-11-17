import assert from "node:assert/strict";
import { describe, it } from "node:test";

import { Buffer } from "node:buffer";

import { AppError } from "../_shared/errors.ts";

import {
  countWords,
  normaliseExtractedText,
  stringList,
  validateAudio,
  validateJobDescription,
  validateJobRole,
  validatePdfUpload,
} from "../_shared/validation.ts";

function reasonOf(fn: () => unknown): string | undefined {
  try {
    fn();
  } catch (err) {
    assert.ok(err instanceof AppError);
    return err.reason;
  }
  assert.fail("expected an error");
}

const pdfBase64 = (body = "%PDF-1.4 minimal") => Buffer.from(body).toString("base64");

describe("validatePdfUpload (FR07)", () => {
  it("accepts a PDF file", () => {
    const pdf = validatePdfUpload("My Resume.pdf", pdfBase64());
    assert.equal(pdf.fileName, "My Resume.pdf");
    assert.ok(pdf.bytes.length > 0);
  });

  it("rejects non-PDF extensions", () => {
    assert.equal(reasonOf(() => validatePdfUpload("resume.docx", pdfBase64())), "invalid-file-type");
  });

  it("rejects files that are not really PDFs", () => {
    const fake = Buffer.from("PK\u0003\u0004 zip content").toString("base64");
    assert.equal(reasonOf(() => validatePdfUpload("resume.pdf", fake)), "invalid-file-type");
  });

  it("rejects empty and oversized files", () => {
    assert.equal(reasonOf(() => validatePdfUpload("resume.pdf", "")), "empty-file");
    const big = Buffer.alloc(5 * 1024 * 1024 + 1, 0x20);
    big.write("%PDF-");
    assert.equal(reasonOf(() => validatePdfUpload("resume.pdf", big.toString("base64"))), "file-too-large");
  });
});

describe("job description and role validation", () => {
  it("requires a job description with enough detail", () => {
    assert.equal(reasonOf(() => validateJobDescription("   ")), "job-description-missing");
    assert.equal(reasonOf(() => validateJobDescription("Java developer")), "job-description-too-short");
    const jd = "We are hiring a junior software engineer with Java, SQL and Git experience.";
    assert.equal(validateJobDescription(`  ${jd}  `), jd);
  });

  it("accepts selected or custom job roles", () => {
    assert.equal(validateJobRole("  Software   Engineer "), "Software Engineer");
    assert.equal(validateJobRole("C++ / .NET Developer"), "C++ / .NET Developer");
    assert.equal(reasonOf(() => validateJobRole("")), "job-role-invalid");
    assert.equal(reasonOf(() => validateJobRole("<script>")), "job-role-invalid");
  });
});

describe("profile lists", () => {
  it("trims, drops blanks and removes case-insensitive duplicates", () => {
    assert.deepEqual(stringList([" Python ", "python", "", "SQL"], "Skills"), ["Python", "SQL"]);
  });

  it("rejects non-text entries", () => {
    assert.throws(() => stringList([1, 2], "Skills"), AppError);
  });
});

describe("audio validation", () => {
  it("accepts supported recordings and rejects unsupported formats", () => {
    const audio = Buffer.alloc(2000, 1).toString("base64");
    assert.equal(validateAudio(audio, "audio/mp4").extension, "m4a");
    assert.equal(reasonOf(() => validateAudio(audio, "video/mp4")), "invalid-audio");
    assert.equal(reasonOf(() => validateAudio("AAAA", "audio/mp4")), "recording-too-short");
  });
});

describe("text helpers", () => {
  it("counts words and normalises extracted text", () => {
    assert.equal(countWords("  one two\nthree "), 3);
    assert.equal(normaliseExtractedText("a   b\r\n\r\n\r\n\r\nc  "), "a b\n\nc");
  });
});
