import Anthropic from "@anthropic-ai/sdk";
import { betaZodOutputFormat } from "@anthropic-ai/sdk/helpers/beta/zod";
import { buildUserMessage, SYSTEM_PROMPT } from "../prompt.js";
import { TeacherTurnSchema, type TeacherTurnOut, type TurnRequest } from "../schema.js";
import { ProviderError, type TeacherProvider } from "./types.js";

export interface ClaudeOptions {
  model: string;
  effort: "low" | "medium" | "high";
  maxTokens: number;
  useFallbacks: boolean;
  timeoutMs: number;
  client?: Anthropic;
}

/**
 * Claude provider. The API key is read by the SDK from ANTHROPIC_API_KEY (or `ant auth login`
 * credentials) on the server only. It is never sent to, or stored in, the Android app.
 */
export class ClaudeProvider implements TeacherProvider {
  readonly name = "claude";
  private readonly client: Anthropic;

  constructor(private readonly opts: ClaudeOptions) {
    this.client = opts.client ?? new Anthropic({ timeout: opts.timeoutMs, maxRetries: 1 });
  }

  async generateTurn(req: TurnRequest): Promise<TeacherTurnOut> {
    try {
      const response = await this.client.beta.messages.parse({
        model: this.opts.model,
        max_tokens: this.opts.maxTokens,
        output_config: { effort: this.opts.effort, format: betaZodOutputFormat(TeacherTurnSchema) },
        system: [{ type: "text", text: SYSTEM_PROMPT, cache_control: { type: "ephemeral" } }],
        messages: [{ role: "user", content: buildUserMessage(req) }],
        ...(this.opts.useFallbacks ? { betas: ["server-side-fallback-2026-07-01"], fallbacks: "default" as const } : {}),
      });
      if (response.stop_reason === "refusal") throw new ProviderError("refused", "model declined");
      if (response.stop_reason === "max_tokens") throw new ProviderError("bad_output", "response truncated");
      const parsed = response.parsed_output;
      if (!parsed) throw new ProviderError("bad_output", "no structured output");
      return parsed;
    } catch (err) {
      if (err instanceof ProviderError) throw err;
      if (err instanceof Anthropic.RateLimitError) throw new ProviderError("rate_limited", "upstream rate limit");
      if (err instanceof Anthropic.AuthenticationError || err instanceof Anthropic.PermissionDeniedError)
        throw new ProviderError("auth", "server AI credentials are invalid");
      if (err instanceof Anthropic.InternalServerError) throw new ProviderError("overloaded", "upstream unavailable");
      if (err instanceof Anthropic.APIConnectionError) throw new ProviderError("upstream", "could not reach AI provider");
      if (err instanceof Anthropic.APIError) throw new ProviderError("upstream", `AI provider error ${err.status}`);
      throw new ProviderError("bad_output", "could not read AI output");
    }
  }
}
