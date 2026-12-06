# English Buddy backend

Small Node/TypeScript server that lets the English Buddy app talk to Claude without putting an AI key on the phone.

```
npm ci
npm run new-token     # device token for DEVICE_TOKENS and the app
npm test              # 16 tests
npm run build && npm start
```

Configuration: `.env.example`. Full guide: `../docs/AI_SETUP.md`.

- `src/schema.ts` – request schema and the structured teacher-turn schema
- `src/prompt.ts` – Buddy's system prompt and per-turn message
- `src/providers/` – `claude.ts` (default), `demo.ts` (scripted, not AI), `types.ts` (adapter interface)
- `src/safety.ts` – input scrubbing, output safety/length/glossary checks, safe fallback turn
- `src/limits.ts`, `src/auth.ts`, `src/app.ts`, `src/server.ts`
