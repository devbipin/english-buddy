export interface Config {
  port: number;
  provider: "claude" | "demo";
  claudeModel: string;
  claudeEffort: "low" | "medium" | "high";
  maxTokens: number;
  useFallbacks: boolean;
  upstreamTimeoutMs: number;
  deviceTokens: string[];
  perMinuteLimit: number;
  dailyTurnLimit: number;
  globalDailyTurnLimit: number;
  trustProxy: boolean;
}

function int(v: string | undefined, d: number, min = 0): number {
  const n = Number.parseInt(v ?? "", 10);
  return Number.isFinite(n) && n >= min ? n : d;
}

/** Reads configuration from environment variables only (see .env.example). */
export function loadConfig(env: NodeJS.ProcessEnv = process.env): Config {
  const provider = (env.AI_PROVIDER ?? "claude").toLowerCase();
  if (provider !== "claude" && provider !== "demo") throw new Error(`Unsupported AI_PROVIDER "${provider}" (use claude or demo)`);
  const effort = (env.CLAUDE_EFFORT ?? "low").toLowerCase();
  if (!["low", "medium", "high"].includes(effort)) throw new Error("CLAUDE_EFFORT must be low, medium or high");
  const deviceTokens = (env.DEVICE_TOKENS ?? "")
    .split(",")
    .map((t) => t.trim())
    .filter(Boolean);
  if (deviceTokens.length === 0) throw new Error("DEVICE_TOKENS is required (comma-separated). Generate one with: npm run new-token");
  if (deviceTokens.some((t) => t.length < 24)) throw new Error("Each device token must be at least 24 characters");
  return {
    port: int(env.PORT, 8787, 1),
    provider,
    claudeModel: env.CLAUDE_MODEL?.trim() || "claude-opus-5-5",
    claudeEffort: effort as Config["claudeEffort"],
    maxTokens: int(env.CLAUDE_MAX_TOKENS, 4000, 512),
    useFallbacks: (env.CLAUDE_USE_FALLBACKS ?? "true").toLowerCase() !== "false",
    upstreamTimeoutMs: int(env.UPSTREAM_TIMEOUT_MS, 45000, 1000),
    deviceTokens,
    perMinuteLimit: int(env.RATE_LIMIT_PER_MINUTE, 20, 1),
    dailyTurnLimit: int(env.DAILY_TURN_LIMIT_PER_DEVICE, 200, 1),
    globalDailyTurnLimit: int(env.GLOBAL_DAILY_TURN_LIMIT, 1000, 1),
    trustProxy: (env.TRUST_PROXY ?? "false").toLowerCase() === "true",
  };
}
