import { createHash } from "node:crypto";
import type { EncodingFailure } from "./failure.ts";
import { ok, type Result } from "./result.ts";

export function sha256Hex(bytes: Uint8Array): Result<string, EncodingFailure> {
  return ok(createHash("sha256").update(bytes).digest("hex"));
}
