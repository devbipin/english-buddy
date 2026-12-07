import Anthropic from "@anthropic-ai/sdk";
import http from "node:http";
import type { AddressInfo } from "node:net";
import { afterAll, beforeAll, describe, expect, it } from "vitest";
import { ClaudeProvider } from "../src/providers/claude.js";
import { ProviderError } from "../src/providers/types.js";
import type { TurnRequest } from "../src/schema.js";

// A local fake of the Messages API, so the real SDK request/parse path is exercised without network or a key.
let next: { status: number; body: unknown } = { status: 200, body: {} };
let lastReq: { headers: http.IncomingHttpHeaders; body: any } | null = null;
let server: http.Server;
let baseURL = "";

beforeAll(async () => {
  server = http.createServer((req, res) => {
    let data = "";
    req.on("data", (c) => (data += c));
    req.on("end", () => {
      lastReq = { headers: req.headers, body: JSON.parse(data || "{}") };
      res.writeHead(next.status, { "content-type": "application/json" });
      res.end(JSON.stringify(next.body));
    });
  });
  await new Promise<void>((r) => server.listen(0, "127.0.0.1", r));
  baseURL = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
});
afterAll(() => server.close());

const req: TurnRequest = {
  mode: "new_words", phase: "start", action: "answer", studentText: "", history: [], difficulty: 1, marathiEnabled: true, glossary: [],
};
const turnJson = {
  teacherSpeech: "Hello {child}! This is an apple.", marathiExplanation: null, activityType: "greeting", question: "Say apple.",
  expectedAnswer: "apple", hint: null, illustration: "emoji:🍎", feedback: "none", nextAction: "wait_for_answer", vocabWordId: null,
};
const message = (text: string, stop_reason = "end_turn") => ({
  id: "msg_1", type: "message", role: "assistant", model: "claude-opus-5-5", stop_reason, stop_sequence: null,
  content: text ? [{ type: "text", text }] : [], usage: { input_tokens: 10, output_tokens: 10 },
});
const provider = () =>
  new ClaudeProvider({
    model: "claude-opus-5-5", effort: "low", maxTokens: 4000, useFallbacks: true, timeoutMs: 5000,
    client: new Anthropic({ apiKey: "test-key-not-real", baseURL, maxRetries: 0 }),
  });

describe("ClaudeProvider", () => {
  it("sends a structured-output request and parses the turn", async () => {
    next = { status: 200, body: message(JSON.stringify(turnJson)) };
    const out = await provider().generateTurn(req);
    expect(out.teacherSpeech).toContain("apple");
    const b = lastReq!.body;
    expect(b.model).toBe("claude-opus-5-5");
    expect(b.output_config.effort).toBe("low");
    expect(b.output_config.format.type).toBe("json_schema");
    expect(b.fallbacks).toBe("default");
    expect(String(lastReq!.headers["anthropic-beta"])).toContain("server-side-fallback-2026-07-01");
    expect(b.system[0].cache_control).toEqual({ type: "ephemeral" });
    expect(JSON.stringify(b.messages)).toContain("Phase: start");
  });

  it("treats a refusal as refused", async () => {
    next = { status: 200, body: message("", "refusal") };
    await expect(provider().generateTurn(req)).rejects.toMatchObject({ kind: "refused" });
  });

  it("maps 429 and 401 to typed provider errors", async () => {
    next = { status: 429, body: { type: "error", error: { type: "rate_limit_error", message: "slow down" } } };
    await expect(provider().generateTurn(req)).rejects.toMatchObject({ kind: "rate_limited" });
    next = { status: 401, body: { type: "error", error: { type: "authentication_error", message: "bad key" } } };
    await expect(provider().generateTurn(req)).rejects.toMatchObject({ kind: "auth" });
  });

  it("rejects output that does not match the schema", async () => {
    next = { status: 200, body: message(JSON.stringify({ teacherSpeech: "hi" })) };
    const err = await provider().generateTurn(req).catch((e) => e);
    expect(err).toBeInstanceOf(ProviderError);
    expect(err.kind).toBe("bad_output");
  });
});

describe("ClaudeProvider.translate", () => {
  it("asks for a structured translation and returns the English", async () => {
    next = { status: 200, body: message(JSON.stringify({ english: "I like mangoes." })) };
    expect(await provider().translate("मला आंबे आवडतात")).toBe("I like mangoes.");
    expect(lastReq!.body.output_config.format.type).toBe("json_schema");
    expect(JSON.stringify(lastReq!.body.messages)).toContain("<child_said>");
  });
  it("maps refusals", async () => {
    next = { status: 200, body: message("", "refusal") };
    await expect(provider().translate("x")).rejects.toMatchObject({ kind: "refused" });
  });
});
