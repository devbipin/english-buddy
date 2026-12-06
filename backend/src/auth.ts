import { createHash, timingSafeEqual } from "node:crypto";

const h = (s: string) => createHash("sha256").update(s).digest();

/** Constant-time device-token check. Returns a short, non-reversible id for limits/logs. */
export function makeTokenChecker(tokens: string[]) {
  const hashes = tokens.map(h);
  return (header: string | undefined): string | null => {
    const m = /^Bearer\s+(.+)$/i.exec(header ?? "");
    if (!m) return null;
    const got = h(m[1].trim());
    let match = -1;
    hashes.forEach((x, i) => {
      if (timingSafeEqual(x, got)) match = i;
    });
    return match >= 0 ? `device-${match}` : null;
  };
}
