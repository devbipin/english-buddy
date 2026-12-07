import request from "supertest";
import { describe, expect, it } from "vitest";
import { createApp } from "../src/app.js";
import { loadConfig } from "../src/config.js";
import { Limiter } from "../src/limits.js";
import { DemoProvider } from "../src/providers/demo.js";
import { ProviderError, type TeacherProvider } from "../src/providers/types.js";
import type { TeacherTurnOut, TurnRequest } from "../src/schema.js";

const TOKEN = "test-token-abcdefghijklmnopqrstuvwxyz";
const config = loadConfig({ DEVICE_TOKENS: TOKEN, AI_PROVIDER: "demo" });

const turn = (p: Partial<TeacherTurnOut> = {}): TeacherTurnOut => ({
  teacherSpeech: "Good job!",
  marathiExplanation: "छान!",
  activityType: "question",
  question: "What is this?",
  expectedAnswer: "apple",
  hint: null,
  illustration: null,
  feedback: "correct",
  nextAction: "wait_for_answer",
  vocabWordId: null,
  ...p,
});

class StubProvider implements TeacherProvider {
  name = "stub";
  seen: TurnRequest[] = [];
  constructor(private readonly impl: () => Promise<TeacherTurnOut>) {}
  generateTurn(req: TurnRequest) {
    this.seen.push(req);
    return this.impl();
  }
}

const body = (p: Record<string, unknown> = {}) => ({
  mode: "new_words",
  phase: "turn",
  action: "answer",
  studentText: "apple",
  history: [],
  difficulty: 1,
  marathiEnabled: true,
  glossary: [{ id: "fruits_apple", word: "apple", marathi: "सफरचंद", sentence: "I eat an apple." }],
  ...p,
});

function make(provider: TeacherProvider, logs: unknown[] = [], limiter?: Limiter) {
  return createApp({ config, provider, limiter, log: (e) => logs.push(e) });
}

describe("POST /v1/teacher/turn", () => {
  it("rejects requests without a valid device token", async () => {
    const app = make(new DemoProvider());
    await request(app).post("/v1/teacher/turn").send(body()).expect(401);
    await request(app).post("/v1/teacher/turn").set("authorization", "Bearer wrong-token-000000000000000").send(body()).expect(401);
  });

  it("rejects malformed or over-sharing requests", async () => {
    const app = make(new DemoProvider());
    const auth = { authorization: `Bearer ${TOKEN}` };
    await request(app).post("/v1/teacher/turn").set(auth).send(body({ mode: "chat" })).expect(400);
    await request(app).post("/v1/teacher/turn").set(auth).send(body({ childSurname: "X" })).expect(400);
    await request(app).post("/v1/teacher/turn").set(auth).send(body({ studentText: "a".repeat(401) })).expect(400);
  });

  it("returns the structured wire format from the demo provider", async () => {
    const res = await request(make(new DemoProvider())).post("/v1/teacher/turn").set("authorization", `Bearer ${TOKEN}`).send(body({ phase: "start" })).expect(200);
    expect(Object.keys(res.body).sort()).toEqual(
      ["activityType", "expectedAnswer", "feedback", "hint", "illustration", "marathiExplanation", "nextAction", "question", "teacherSpeech", "vocabWordId"].sort(),
    );
    expect(res.body.teacherSpeech).toContain("Demo server");
    expect(res.body.vocabWordId).toBe("fruits_apple");
    expect(res.body.feedback).toBe("none");
  });

  it("replaces unsafe model output with a safe turn", async () => {
    const app = make(new StubProvider(async () => turn({ teacherSpeech: "Visit www.example.com now" })));
    const res = await request(app).post("/v1/teacher/turn").set("authorization", `Bearer ${TOKEN}`).send(body()).expect(200);
    expect(res.body.teacherSpeech).not.toContain("example.com");
    expect(res.body.feedback).toBe("none");
  });

  it("drops vocabulary ids that are not in the verified glossary and Marathi when disabled", async () => {
    const app = make(new StubProvider(async () => turn({ vocabWordId: "made_up", illustration: "word:made_up" })));
    const res = await request(app).post("/v1/teacher/turn").set("authorization", `Bearer ${TOKEN}`).send(body({ marathiEnabled: false })).expect(200);
    expect(res.body.vocabWordId).toBeNull();
    expect(res.body.illustration).toBeNull();
    expect(res.body.marathiExplanation).toBeNull();
  });

  it("clips very long speech", async () => {
    const app = make(new StubProvider(async () => turn({ teacherSpeech: "word ".repeat(300) })));
    const res = await request(app).post("/v1/teacher/turn").set("authorization", `Bearer ${TOKEN}`).send(body()).expect(200);
    expect(res.body.teacherSpeech.length).toBeLessThanOrEqual(501);
  });

  it("scrubs contact details before calling the provider and never logs the child's words", async () => {
    const logs: unknown[] = [];
    const stub = new StubProvider(async () => turn());
    await request(make(stub, logs)).post("/v1/teacher/turn").set("authorization", `Bearer ${TOKEN}`)
      .send(body({ studentText: "my number is 9876543210 and mail a@b.com" })).expect(200);
    expect(stub.seen[0].studentText).not.toContain("9876543210");
    expect(stub.seen[0].studentText).not.toContain("a@b.com");
    expect(JSON.stringify(logs)).not.toContain("my number");
  });

  it("maps provider failures to statuses the app understands", async () => {
    const auth = { authorization: `Bearer ${TOKEN}` };
    const err = (k: ProviderError["kind"]) => make(new StubProvider(async () => { throw new ProviderError(k, k); }));
    await request(err("rate_limited")).post("/v1/teacher/turn").set(auth).send(body()).expect(429);
    await request(err("overloaded")).post("/v1/teacher/turn").set(auth).send(body()).expect(503);
    await request(err("auth")).post("/v1/teacher/turn").set(auth).send(body()).expect(502);
    const refused = await request(err("refused")).post("/v1/teacher/turn").set(auth).send(body()).expect(200);
    expect(refused.body.activityType).toBe("question");
  });

  it("enforces per-minute and daily limits", async () => {
    let t = Date.parse("2026-12-06T10:00:00Z");
    const limiter = new Limiter(2, 3, 100, () => t);
    const app = make(new DemoProvider(), [], limiter);
    const send = () => request(app).post("/v1/teacher/turn").set("authorization", `Bearer ${TOKEN}`).send(body());
    await send().expect(200);
    await send().expect(200);
    expect((await send().expect(429)).body.error).toBe("rate_limited");
    t += 61_000;
    await send().expect(200);
    t += 61_000;
    expect((await send().expect(429)).body.error).toBe("daily_limit");
    t += 24 * 3600_000;
    await send().expect(200);
  });

  it("forces end_session on finish", async () => {
    const app = make(new StubProvider(async () => turn({ nextAction: "wait_for_answer" })));
    const res = await request(app).post("/v1/teacher/turn").set("authorization", `Bearer ${TOKEN}`).send(body({ phase: "finish" })).expect(200);
    expect(res.body.nextAction).toBe("end_session");
  });

  it("health check reports the provider", async () => {
    const res = await request(make(new DemoProvider())).get("/healthz").expect(200);
    expect(res.body).toMatchObject({ ok: true, provider: "demo" });
  });
});

describe("config", () => {
  it("requires device tokens and defaults to Claude", () => {
    expect(() => loadConfig({})).toThrow(/DEVICE_TOKENS/);
    expect(() => loadConfig({ DEVICE_TOKENS: "short" })).toThrow();
    const c = loadConfig({ DEVICE_TOKENS: TOKEN });
    expect(c.provider).toBe("claude");
    expect(c.claudeModel).toBe("claude-opus-5-5");
    expect(c.claudeEffort).toBe("low");
    expect(loadConfig({ DEVICE_TOKENS: TOKEN, CLAUDE_MODEL: "claude-haiku-5-5" }).claudeModel).toBe("claude-haiku-5-5");
  });
});

describe("POST /v1/translate", () => {
  const auth = { authorization: `Bearer ${TOKEN}` };
  class Translator extends StubProvider {
    constructor(private readonly out: () => Promise<string>) {
      super(async () => turn());
    }
    lastInput = "";
    async translate(m: string) {
      this.lastInput = m;
      return this.out();
    }
  }

  it("translates with auth, scrubs contact details and never logs the sentence", async () => {
    const logs: unknown[] = [];
    const t = new Translator(async () => "I like mangoes.");
    const res = await request(make(t, logs)).post("/v1/translate").set(auth).send({ marathi: "मला आंबे आवडतात 9876543210" }).expect(200);
    expect(res.body).toEqual({ english: "I like mangoes." });
    expect(t.lastInput).not.toContain("9876543210");
    expect(JSON.stringify(logs)).not.toContain("आंबे");
  });

  it("rejects bad tokens and bad bodies", async () => {
    const t = new Translator(async () => "Hi.");
    await request(make(t)).post("/v1/translate").send({ marathi: "नमस्कार" }).expect(401);
    await request(make(t)).post("/v1/translate").set(auth).send({ marathi: "" }).expect(400);
    await request(make(t)).post("/v1/translate").set(auth).send({ marathi: "x", extra: 1 }).expect(400);
  });

  it("returns 422 for unsuitable output and 501 when the provider cannot translate", async () => {
    await request(make(new Translator(async () => "Let's try a different sentence."))).post("/v1/translate").set(auth).send({ marathi: "x" }).expect(422);
    await request(make(new Translator(async () => "go to www.bad.com"))).post("/v1/translate").set(auth).send({ marathi: "x" }).expect(422);
    await request(make(new DemoProvider())).post("/v1/translate").set(auth).send({ marathi: "x" }).expect(501);
  });
});
