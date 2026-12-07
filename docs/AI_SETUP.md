# Live AI teacher: setup guide

The live AI teacher is **optional**. Without it, the app uses Buddy's offline Practice teacher (rule-based lessons from the built-in content), and the classroom says "📚 Practice teacher (offline lessons)". With it, the classroom says "🟢 Live AI teacher (online)".

## How it fits together

```
Phone (English Buddy app)  --HTTPS + device token-->  English Buddy backend  --API key-->  Claude (Anthropic)
        no AI key here                                  keeps the key in env vars
```

- The **AI key lives only on the backend**, in an environment variable. It is never in the app, the APK or the phone.
- The phone authenticates with a **device token** you create. If a token leaks, remove it from `DEVICE_TOKENS` and make a new one; no AI key is exposed.
- The backend asks Claude for a **structured reply** (speech, Marathi help, activity type, question, expected answer, hint, picture, feedback, next step). The backend checks it, and the app checks it again, before Buddy says anything.
- If anything fails (no internet, timeout, limit reached, bad reply), the app switches to the offline teacher and tells the child kindly.

## 1. Run the backend

Requirements: Node.js 20 or later.

```
cd backend
npm ci
npm run new-token          # prints a random device token; copy it
cp .env.example .env       # then edit .env
```

In `.env` set at least:

```
DEVICE_TOKENS=<the token you just printed>
```

**Claude credentials** (pick one):
- On your own computer: run `ant auth login` (browser sign-in to a Claude Console account; no key to copy). The SDK picks it up automatically.
- On a server: create an API key in the Claude Console and set `ANTHROPIC_API_KEY=...` in the server's environment or secret manager.

If Claude Code ever warns you that its own `/login` is expiring, run `/login` there first, so it doesn't switch to this Console sign-in.

Start it:

```
npm run build && npm start         # or: npm run dev   (auto-reload)
curl http://localhost:8787/healthz # {"ok":true,"provider":"claude","model":"claude-opus-5-5"}
```

Note: `.env` is not loaded automatically. Export the variables (e.g. `set -a; source .env; set +a`) or use your host's environment settings. Docker: `docker build -t english-buddy-backend . && docker run --env-file .env -p 8787:8787 english-buddy-backend`.

### Make it reachable over HTTPS

The app requires `https://` in release builds. Options:
- Any small Node host or container platform (Render, Railway, Fly.io, Google Cloud Run, a VPS behind Caddy/nginx). Set `TRUST_PROXY=true` when behind a load balancer.
- For a quick test from home: a tunnel such as Cloudflare Tunnel gives you an HTTPS address for your laptop.
- Emulator testing only: debug builds may use `http://10.0.2.2:8787` (your computer as seen from the emulator).

## 2. Connect the app

On the phone: **Profile › Parent dashboard** (enter PIN) **› Settings › Live AI teacher**

1. Turn on **Enable live AI teacher**.
2. **Backend URL**: e.g. `https://buddy.example.com`
3. **Device access token**: the token from `npm run new-token`.
4. Tap **Save AI settings**. Optionally set the **Daily AI limit** (teacher turns per day on this phone).

Then open **AI Teacher** and start any session. The label at the top shows which teacher is active.

## Settings reference (backend `.env`)

| Variable | Default | Meaning |
|---|---|---|
| `AI_PROVIDER` | `claude` | `claude` = live AI. `demo` = scripted replies marked "(Demo server, not AI)", only for testing the connection |
| `ANTHROPIC_API_KEY` | – | Claude API key (or use `ant auth login`) |
| `CLAUDE_MODEL` | `claude-opus-5-5` | Any current Claude model id. `claude-haiku-5-5` is faster and cheaper; try it if replies feel slow |
| `CLAUDE_EFFORT` | `low` | `low` / `medium` / `high`. Low keeps replies quick for a child |
| `CLAUDE_MAX_TOKENS` | `4000` | Upper bound per reply (includes the model's thinking) |
| `CLAUDE_USE_FALLBACKS` | `true` | If Claude declines a request for policy reasons, the API retries it on its recommended fallback model |
| `UPSTREAM_TIMEOUT_MS` | `45000` | How long to wait for Claude. The app itself gives up after 20 s and switches to offline lessons |
| `DEVICE_TOKENS` | – (required) | Comma-separated tokens, ≥ 24 characters each |
| `RATE_LIMIT_PER_MINUTE` | `20` | Per device |
| `DAILY_TURN_LIMIT_PER_DEVICE` | `200` | Per device per UTC day |
| `GLOBAL_DAILY_TURN_LIMIT` | `1000` | All devices together: a hard cap on your AI bill |
| `PORT` | `8787` | |
| `TRUST_PROXY` | `false` | `true` behind a reverse proxy |

Limits are kept in memory, so they reset if the server restarts. Run one instance.

## API (for developers)

`POST /v1/teacher/turn` with `Authorization: Bearer <device token>`:

```json
{ "mode": "new_words", "phase": "start|turn|finish", "action": "answer|repeat|hint|explainMarathi|skip",
  "studentText": "it is a {child} apple", "history": [{"role": "teacher|student", "text": "…"}],
  "difficulty": 1, "marathiEnabled": true,
  "glossary": [{"id": "fruits_apple", "word": "apple", "marathi": "सफरचंद", "sentence": "I eat an apple."}] }
```

Reply (all fields always present; unused ones are `null`):

```json
{ "teacherSpeech": "…", "marathiExplanation": null, "activityType": "question", "question": "…",
  "expectedAnswer": "apple", "hint": "…", "illustration": "word:fruits_apple", "feedback": "correct",
  "nextAction": "wait_for_answer", "vocabWordId": "fruits_apple" }
```

`POST /v1/translate` with the same token: `{"marathi": "मला आंबे आवडतात"}` → `{"english": "I like mangoes."}` (422 if unsuitable for a child, 501 if the provider can't translate). Used by the Say it in English module; it counts toward the same limits.

Statuses: 400 bad request, 401 bad token, 429 rate/daily limit, 502 server AI credentials wrong, 503 AI unavailable. A refused or unsafe AI reply is replaced with a safe, friendly turn (HTTP 200).

## Using a different AI provider

The backend is provider-independent: implement `TeacherProvider` (`backend/src/providers/types.ts`, one method `generateTurn(request) → TeacherTurnOut`), add it to `src/server.ts` and `src/config.ts`, and reuse the existing safety layer and tests. Only Claude and the demo provider are included; no other provider has been implemented or tested.

## Cost control checklist

- Keep `GLOBAL_DAILY_TURN_LIMIT` and the app's **Daily AI limit** low to start (e.g. 40 turns/day).
- Set a monthly spend limit in the Claude Console.
- Watch `turn_ok` / `turn_error` lines in the server log (they contain counts and timings only, never the child's words).
