import { createApp } from "./app.js";
import { loadConfig } from "./config.js";
import { ClaudeProvider } from "./providers/claude.js";
import { DemoProvider } from "./providers/demo.js";
import type { TeacherProvider } from "./providers/types.js";

const config = loadConfig();
const provider: TeacherProvider =
  config.provider === "demo"
    ? new DemoProvider()
    : new ClaudeProvider({
        model: config.claudeModel,
        effort: config.claudeEffort,
        maxTokens: config.maxTokens,
        useFallbacks: config.useFallbacks,
        timeoutMs: config.upstreamTimeoutMs,
      });

createApp({ config, provider }).listen(config.port, () => {
  console.log(`English Buddy backend on :${config.port} (provider=${provider.name}${provider.name === "claude" ? `, model=${config.claudeModel}` : ""})`);
});
