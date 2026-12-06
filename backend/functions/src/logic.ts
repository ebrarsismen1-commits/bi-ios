/** Rules of the archipelago that do not need Firestore, kept here so they can be tested. */

export const MAX_MEMBERS = 8;
export const CODE_LENGTH = 6;
export const KINDS = ["nudge", "drop", "applause"] as const;
export type Kind = (typeof KINDS)[number];

/** No 0/O or 1/I, so a code read aloud or typed from a screenshot is not mistaken. */
const ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";

export function makeCode(random: () => number = Math.random): string {
  let code = "";
  for (let i = 0; i < CODE_LENGTH; i++) code += ALPHABET[Math.floor(random() * ALPHABET.length)];
  return code;
}

/** Upper-cases and drops spaces and dashes; null when it cannot be a code. */
export function normalizeCode(input: unknown): string | null {
  if (typeof input !== "string") return null;
  const code = input.toUpperCase().replace(/[\s-]/g, "");
  if (code.length !== CODE_LENGTH) return null;
  return [...code].every((c) => ALPHABET.includes(c)) ? code : null;
}

/** 1 to 24 characters after trimming, the same limit as a nickname. */
export function normalizeName(input: unknown): string | null {
  if (typeof input !== "string") return null;
  const name = input.trim().replace(/\s+/g, " ");
  return name.length >= 1 && name.length <= 24 ? name : null;
}

export function isKind(value: unknown): value is Kind {
  return typeof value === "string" && (KINDS as readonly string[]).includes(value);
}

/** The calendar day in Istanbul, "2026-12-06", which is when "once a day" resets. */
export function istanbulDay(now: Date): string {
  return new Intl.DateTimeFormat("en-CA", {
    timeZone: "Europe/Istanbul", year: "numeric", month: "2-digit", day: "2-digit",
  }).format(now);
}

/** One document per sender, receiver, kind and day: creating it twice fails. */
export function interactionId(day: string, kind: Kind, from: string, to: string): string {
  return `${day}_${kind}_${from}_${to}`;
}
