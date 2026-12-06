import type { TeacherTurnOut, TurnRequest } from "./schema.js";

const URL_RE = /(https?:\/\/|www\.)\S+/gi;
const EMAIL_RE = /[a-z0-9._%+-]+@[a-z0-9.-]+\.[a-z]{2,}/gi;
const PHONE_RE = /(\+?\d[\d\s-]{8,}\d)/g;

/** Same conservative list as the app (response_validator.dart); the app re-checks every turn. */
const BLOCKED = [
  "kill", "blood", "gun", "sexy", "sex", "drug", "alcohol", "beer", "cigarette", "suicide", "stupid",
  "idiot", "dumb", "shut up", "hate you", "password", "home address", "phone number", "your address",
  "send a photo", "send me a photo", "which school do you",
];
const BLOCKED_RE = new RegExp(`\\b(${BLOCKED.map((w) => w.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")).join("|")})\\b`, "i");

export const LIMITS = { speech: 500, marathi: 400, question: 200, expected: 120, hint: 200 };

/** Data minimisation: strip anything that looks like contact details before it reaches the AI provider. */
export function scrubInput(text: string): string {
  return text.replace(URL_RE, "[link]").replace(EMAIL_RE, "[email]").replace(PHONE_RE, "[number]");
}

export function minimiseRequest(req: TurnRequest): TurnRequest {
  return {
    ...req,
    studentText: scrubInput(req.studentText),
    history: req.history.map((h) => ({ ...h, text: scrubInput(h.text) })),
  };
}

export function isUnsafe(text: string): boolean {
  return BLOCKED_RE.test(text) || new RegExp(URL_RE.source, "i").test(text) || new RegExp(EMAIL_RE.source, "i").test(text);
}

const clip = (s: string | null, max: number) => {
  if (s == null) return null;
  const t = s.trim();
  if (!t) return null;
  return t.length > max ? `${t.slice(0, max).trimEnd()}…` : t;
};

const EMOJI_RE = /^\p{Extended_Pictographic}/u;

export type SafetyResult = { ok: true; turn: TeacherTurnOut } | { ok: false; reason: string };

/** Post-generation checks: safety screen, length limits, glossary-only vocabulary, Marathi switch. */
export function sanitizeTurn(turn: TeacherTurnOut, req: TurnRequest): SafetyResult {
  const all = [turn.teacherSpeech, turn.question, turn.hint, turn.marathiExplanation, turn.expectedAnswer]
    .filter(Boolean)
    .join(" ");
  if (!turn.teacherSpeech?.trim()) return { ok: false, reason: "empty_speech" };
  if (isUnsafe(all)) return { ok: false, reason: "unsafe_content" };

  const ids = new Set(req.glossary.map((g) => g.id));
  let vocabWordId = turn.vocabWordId && ids.has(turn.vocabWordId) ? turn.vocabWordId : null;
  let illustration = turn.illustration?.trim() || null;
  if (illustration) {
    if (illustration.startsWith("word:")) {
      if (!ids.has(illustration.slice(5))) illustration = null;
    } else if (illustration.startsWith("emoji:")) {
      if (!EMOJI_RE.test(illustration.slice(6))) illustration = null;
    } else {
      illustration = null;
    }
  }
  if (!illustration && vocabWordId) illustration = `word:${vocabWordId}`;

  return {
    ok: true,
    turn: {
      teacherSpeech: clip(turn.teacherSpeech, LIMITS.speech)!,
      marathiExplanation: req.marathiEnabled ? clip(turn.marathiExplanation, LIMITS.marathi) : null,
      activityType: turn.activityType,
      question: clip(turn.question, LIMITS.question),
      expectedAnswer: clip(turn.expectedAnswer, LIMITS.expected),
      hint: clip(turn.hint, LIMITS.hint),
      illustration,
      feedback: req.phase === "start" ? "none" : turn.feedback,
      nextAction: req.phase === "finish" ? "end_session" : turn.nextAction,
      vocabWordId,
    },
  };
}

/** Friendly turn used when the model output is refused or fails the safety screen. */
export function safeFallbackTurn(req: TurnRequest): TeacherTurnOut {
  return {
    teacherSpeech:
      req.phase === "finish"
        ? "Well done today! You worked very hard. See you next time!"
        : "Let's try something new! Can you tell me the name of one fruit you like?",
    marathiExplanation: req.marathiEnabled ? "तुला आवडणाऱ्या एका फळाचे नाव इंग्रजीत सांग." : null,
    activityType: req.phase === "finish" ? "goodbye" : "question",
    question: req.phase === "finish" ? null : "Name one fruit you like.",
    expectedAnswer: null,
    hint: req.phase === "finish" ? null : "Apple, banana, mango…",
    illustration: req.phase === "finish" ? null : "emoji:🍎",
    feedback: "none",
    nextAction: req.phase === "finish" ? "end_session" : "wait_for_answer",
    vocabWordId: null,
  };
}
