import express, { type Request, type Response } from "express";
import helmet from "helmet";
import { makeTokenChecker } from "./auth.js";
import type { Config } from "./config.js";
import { Limiter } from "./limits.js";
import { ProviderError, type TeacherProvider } from "./providers/types.js";
import { minimiseRequest, safeFallbackTurn, sanitizeTurn } from "./safety.js";
import { TurnRequestSchema } from "./schema.js";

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

  app.use((_req, res) => res.status(404).json({ error: "not_found" }));
  return app;
}
