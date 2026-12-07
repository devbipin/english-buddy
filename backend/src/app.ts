import express, { type Request, type Response } from "express";
import helmet from "helmet";
import { makeTokenChecker } from "./auth.js";
import type { Config } from "./config.js";
import { Limiter } from "./limits.js";
import { ProviderError, type TeacherProvider } from "./providers/types.js";
import { isUnsafe, LIMITS, minimiseRequest, safeFallbackTurn, sanitizeTurn, scrubInput } from "./safety.js";
import { TranslateRequestSchema, TurnRequestSchema } from "./schema.js";

export interface AppDeps {
  config: Config;
  provider: TeacherProvider;
  limiter?: Limiter;
  log?: (event: Record<string, unknown>) => void;
}

/**
 * HTTP API used by the English Buddy app.
 * Privacy: request bodies (the child's words) are never logged or stored; only counters and error kinds.
 */
export function createApp({ config, provider, limiter, log = (e) => console.log(JSON.stringify(e)) }: AppDeps) {
  const app = express();
  app.disable("x-powered-by");
  if (config.trustProxy) app.set("trust proxy", 1);
  app.use(helmet());
  app.use(express.json({ limit: "32kb" }));

  const checkToken = makeTokenChecker(config.deviceTokens);
  const lim = limiter ?? new Limiter(config.perMinuteLimit, config.dailyTurnLimit, config.globalDailyTurnLimit);

  app.get("/healthz", (_req, res) => {
    res.json({ ok: true, provider: provider.name, model: provider.name === "claude" ? config.claudeModel : null });
  });

  app.post("/v1/teacher/turn", async (req: Request, res: Response) => {
    const device = checkToken(req.header("authorization"));
    if (!device) return res.status(401).json({ error: "unauthorized" });

    const parsed = TurnRequestSchema.safeParse(req.body);
    if (!parsed.success) return res.status(400).json({ error: "invalid_request" });

    const blocked = lim.take(device);
    if (blocked) return res.status(429).json({ error: blocked });

    const request = minimiseRequest(parsed.data);
    const started = Date.now();
    try {
      const raw = await provider.generateTurn(request);
      const safe = sanitizeTurn(raw, request);
      if (!safe.ok) {
        log({ event: "turn_replaced", reason: safe.reason, device });
        return res.json(safeFallbackTurn(request));
      }
      log({ event: "turn_ok", device, mode: request.mode, phase: request.phase, ms: Date.now() - started });
      return res.json(safe.turn);
    } catch (err) {
      const kind = err instanceof ProviderError ? err.kind : "upstream";
      log({ event: "turn_error", kind, device, ms: Date.now() - started });
      switch (kind) {
        case "refused":
        case "bad_output":
          return res.json(safeFallbackTurn(request));
        case "rate_limited":
          return res.status(429).json({ error: "rate_limited" });
        case "auth":
          return res.status(502).json({ error: "server_misconfigured" });
        default:
          return res.status(503).json({ error: "unavailable" });
      }
    }
  });

  /** Marathi → English for the "Say it in English" module. The sentence is never logged. */
  app.post("/v1/translate", async (req: Request, res: Response) => {
    const device = checkToken(req.header("authorization"));
    if (!device) return res.status(401).json({ error: "unauthorized" });
    const parsed = TranslateRequestSchema.safeParse(req.body);
    if (!parsed.success) return res.status(400).json({ error: "invalid_request" });
    if (!provider.translate) return res.status(501).json({ error: "not_supported" });
    const blocked = lim.take(device);
    if (blocked) return res.status(429).json({ error: blocked });
    const started = Date.now();
    try {
      let english = (await provider.translate(scrubInput(parsed.data.marathi))).trim();
      if (english.length > LIMITS.question) english = `${english.slice(0, LIMITS.question).trimEnd()}…`;
      if (!english || isUnsafe(english) || /^let.?s try a different sentence/i.test(english)) {
        log({ event: "translate_replaced", device });
        return res.status(422).json({ error: "unsuitable" });
      }
      log({ event: "translate_ok", device, ms: Date.now() - started });
      return res.json({ english });
    } catch (err) {
      const kind = err instanceof ProviderError ? err.kind : "upstream";
      log({ event: "translate_error", kind, device, ms: Date.now() - started });
      if (kind === "rate_limited") return res.status(429).json({ error: "rate_limited" });
      if (kind === "refused" || kind === "bad_output") return res.status(422).json({ error: "unsuitable" });
      if (kind === "auth") return res.status(502).json({ error: "server_misconfigured" });
      return res.status(503).json({ error: "unavailable" });
    }
  });

  app.use((_req, res) => res.status(404).json({ error: "not_found" }));
  return app;
}
