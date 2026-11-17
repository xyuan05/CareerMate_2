import { extractText as extractPdfText, getDocumentProxy } from "unpdf";

import { normaliseExtractedText } from "./validation.ts";

/** Resume text extraction (FR08). Returns an empty string when the PDF cannot be read. */
export async function extractText(bytes: Uint8Array): Promise<string> {
  try {
    // pdf.js may take ownership of the buffer, so pass a copy.
    const pdf = await getDocumentProxy(new Uint8Array(bytes));
    try {
      const { text } = await extractPdfText(pdf, { mergePages: false });
      return normaliseExtractedText(text.join("\n\n"));
    } finally {
      await pdf.cleanup();
    }
  } catch {
    return "";
  }
}
