import { z } from "zod";

/** Wire values shared with the Flutter app (lib/core/services/ai/teacher_models.dart). */
export const SESSION_MODES = [
  "teach_english", "new_words", "speaking", "story", "phonics", "questions", "grammar", "revise",
] as const;
export const ACTIVITY_TYPES = [
  "greeting", "question", "repeat_after_me", "explanation", "story", "phonics", "quiz", "revision", "goodbye",
] as const;
export const FEEDBACK = ["none", "correct", "almost", "incorrect", "needs_repeat"] as const;
export const NEXT_ACTIONS = ["wait_for_answer", "continue", "end_session"] as const;
export const STUDENT_ACTIONS = ["answer", "repeat", "hint", "explainMarathi", "skip"] as const;

const shortText = (max: number) => z.string().max(max);

/** Request sent by the app. Strict: unknown fields are rejected so nothing extra leaks in. */
export const TurnRequestSchema = z
  .object({
    mode: z.enum(SESSION_MODES),
    phase: z.enum(["start", "turn", "finish"]),
    action: z.enum(STUDENT_ACTIONS).default("answer"),
    studentText: shortText(400).default(""),
    history: z
      .array(z.object({ role: z.enum(["teacher", "student"]), text: shortText(800) }).strict())
      .max(12)
      .default([]),
    difficulty: z.number().int().min(1).max(3).default(1),
    marathiEnabled: z.boolean().default(true),
    glossary: z
      .array(
        z
          .object({ id: shortText(80), word: shortText(60), marathi: shortText(120), sentence: shortText(200) })
          .strict(),
      )
      .max(30)
      .default([]),
  })
  .strict();
export type TurnRequest = z.infer<typeof TurnRequestSchema>;

/**
 * Structured output the model must produce. Every field is present; optional ones are null.
 * Length limits are enforced after generation by the safety layer (safety.ts).
 */
export const TeacherTurnSchema = z.object({
  teacherSpeech: z.string().describe("What Buddy says aloud, in simple English for a 7-8 year old. 1-3 short sentences."),
  marathiExplanation: z.string().nullable().describe("Short Marathi (Devanagari) help, or null."),
  activityType: z.enum(ACTIVITY_TYPES),
  question: z.string().nullable().describe("The single question or task the child should answer now, or null."),
  expectedAnswer: z.string().nullable().describe("Short expected answer; alternatives separated by |. Null if open-ended."),
  hint: z.string().nullable(),
  illustration: z
    .string()
    .nullable()
    .describe("'word:<glossary id>' or 'emoji:<one emoji>' or null. Never invent glossary ids."),
  feedback: z.enum(FEEDBACK).describe("Judgement of the child's LAST answer; 'none' if there was nothing to judge."),
  nextAction: z.enum(NEXT_ACTIONS),
  vocabWordId: z.string().nullable().describe("Glossary id of the word being practised, or null."),
});
export type TeacherTurnOut = z.infer<typeof TeacherTurnSchema>;

/** Marathi → English request from the "Say it in English" module. */
export const TranslateRequestSchema = z.object({ marathi: z.string().min(1).max(300) }).strict();

export const TranslationSchema = z.object({
  english: z.string().describe("The child's sentence in simple, natural English that a Grade 2 child can say aloud."),
});
