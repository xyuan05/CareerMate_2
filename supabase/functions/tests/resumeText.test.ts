import assert from "node:assert/strict";
import { Buffer } from "node:buffer";
import { describe, it } from "node:test";

import { extractText } from "../_shared/resumeTextService.ts";

/** Builds a minimal single-page text PDF so extraction can be tested without fixtures. */
function buildPdf(lines: string[]): Buffer {
  const content =
    "BT /F1 12 Tf 72 720 Td 14 TL " +
    lines.map((l) => `(${l.replace(/[()\\]/g, "\\$&")}) Tj T*`).join(" ") +
    " ET";
  const objects = [
    "<< /Type /Catalog /Pages 2 0 R >>",
    "<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
    "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >>",
    `<< /Length ${Buffer.byteLength(content)} >>\nstream\n${content}\nendstream`,
    "<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>",
  ];
  let pdf = "%PDF-1.4\n";
  const offsets: number[] = [];
  objects.forEach((obj, i) => {
    offsets.push(Buffer.byteLength(pdf));
    pdf += `${i + 1} 0 obj\n${obj}\nendobj\n`;
  });
  const xref = Buffer.byteLength(pdf);
  pdf += `xref\n0 ${objects.length + 1}\n0000000000 65535 f \n`;
  offsets.forEach((o) => (pdf += `${String(o).padStart(10, "0")} 00000 n \n`));
  pdf += `trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\nstartxref\n${xref}\n%%EOF`;
  return Buffer.from(pdf, "latin1");
}

describe("resume text extraction (FR08)", () => {
  it("extracts readable text from a PDF", async () => {
    const text = await extractText(buildPdf(["Jane Tan", "Bachelor of Software Engineering", "Skills: Flutter, SQL"]));
    assert.match(text, /Jane Tan/);
    assert.match(text, /Skills: Flutter, SQL/);
  });

  it("returns an empty string for a corrupted PDF", async () => {
    assert.equal(await extractText(Buffer.from("%PDF-1.4 broken")), "");
  });
});
