import type { TeacherTurnOut, TurnRequest } from "../schema.js";
import type { TeacherProvider } from "./types.js";

/**
 * Scripted provider for local testing of the app <-> backend connection without an AI key.
 * It is NOT an AI: every response says so, and /healthz reports provider "demo".
 */
export class DemoProvider implements TeacherProvider {
  readonly name = "demo";
  async generateTurn(req: TurnRequest): Promise<TeacherTurnOut> {
    const g = req.glossary[0];
    if (req.phase === "finish") {
      return base({ teacherSpeech: "(Demo server) Great work today, {child}! Bye bye!", activityType: "goodbye", nextAction: "end_session" });
    }
    if (req.phase === "start") {
      return base({
        teacherSpeech: g
          ? `(Demo server, not AI) Hello {child}! This is ${g.word}. Can you say "${g.word}"?`
          : "(Demo server, not AI) Hello {child}! Can you say \"apple\"?",
        question: g ? `Say "${g.word}".` : 'Say "apple".',
        expectedAnswer: g ? g.word : "apple",
        vocabWordId: g?.id ?? null,
        illustration: g ? `word:${g.id}` : "emoji:🍎",
        marathiExplanation: req.marathiEnabled && g ? `${g.word} म्हणजे ${g.marathi}.` : null,
      });
    }
    const target = (g?.word ?? "apple").toLowerCase();
    const said = req.studentText.toLowerCase();
    const ok = said.includes(target);
    return base({
      teacherSpeech: ok ? "(Demo server) Well done! That is right." : `(Demo server) Nice try! Say "${target}".`,
      feedback: ok ? "correct" : "almost",
      question: `Say "${target}".`,
      expectedAnswer: target,
      vocabWordId: g?.id ?? null,
      illustration: g ? `word:${g.id}` : "emoji:🍎",
    });
  }
}

function base(p: Partial<TeacherTurnOut>): TeacherTurnOut {
  return {
    teacherSpeech: "",
    marathiExplanation: null,
    activityType: "question",
    question: null,
    expectedAnswer: null,
    hint: null,
    illustration: null,
    feedback: "none",
    nextAction: "wait_for_answer",
    vocabWordId: null,
    ...p,
  };
}
