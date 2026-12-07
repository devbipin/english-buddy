# Known limitations

Honest list of what is not done, not verified, or depends on something outside the app.

## Not verified in this build
- **No APK was built.** The build machine had no Android SDK (Google's download servers were blocked). All Dart code is analysed and tested, but Gradle, the Android manifest merge, permissions on a real phone, TTS voices and speech recognition have **not** been run on a device. First build on your computer may surface Android-side issues.
- **The live Claude connection has not been called for real.** The backend's Claude code path is tested against a local fake of the API (request shape, structured output parsing, refusal, 401/429), not against Anthropic's servers, because no key was used here. Do a first real test with `AI_PROVIDER=claude` and watch the log.
- The debug-only network setting that lets the emulator reach `http://10.0.2.2` is written but untested.

## Content
- **Marathi text was written by AI** (word meanings, sentences, grammar explanations, hints). It needs review by a native Marathi speaker before the child relies on it. Edit `tool/content/*` and rebuild.
- Pictures are **emoji** (rendered by the phone's emoji font), so they look a little different per phone. Words without a good emoji show a letter tile.
- Story and sentence content is original and simple, but has not been reviewed by a teacher.

## Audio and speech
- **No phoneme recordings are bundled.** Phonics plays the keyword word ("sh as in ship") with TTS instead of an isolated sound, because TTS cannot say isolated phonemes reliably. Add real recordings later: see `ADDING_AUDIO.md`.
- Voice quality depends on the phone's TTS engine. If "English (India)" is not installed, the app falls back to another English voice. Marathi TTS is used only if the phone has it.
- Speech recognition uses the phone's Google speech service. Children's speech is often recognised poorly; the app asks to repeat on low confidence and accepts small slips, but it **cannot judge pronunciation**. Some phones need internet for recognition.
- Hands-free mode listens only after Buddy finishes speaking; on some phones with loud speakers, echo may still be picked up. Push-to-talk is the default.

## Say it in English (Marathi → English)
- Translations that are not in the built-in phrasebook come from a machine (Google ML Kit on the phone, or the AI if enabled). They can be wrong or sound unnatural, so the screen labels the source. ML Kit's Marathi quality has not been checked here.
- Spoken Marathi uses Google's speech service, usually online. Android's list of 'supported' languages only shows offline packs, so the app no longer relies on it; if the phone returns English letters instead of Marathi, the child is asked to speak again or type.
- The first use downloads the ML Kit translator (~30 MB) and needs internet; after that it works offline.

## Writing
- Free writing, dictation and picture writing are **self-checked** (the child compares with the model answer). There is no handwriting recognition (e.g. ML Kit Digital Ink is not integrated).
- Tracing checks shape coverage and staying on the path, not stroke order.

## AI teacher
- The app gives up on the backend after 20 seconds and continues offline. With `claude-opus-5-5`, replies usually arrive well within that at `low` effort, but if they feel slow, use `CLAUDE_MODEL=claude-haiku-5-5`.
- Backend limits are in-memory and reset on restart. One server instance only.
- Only Claude (and a scripted demo) are implemented; other providers need an adapter.
- The AI's output is filtered with a word list and structure checks. That reduces risk but cannot guarantee every reply is ideal; a parent should try sessions first.

## Data
- Progress is stored only on the phone (SQLite). There is no cloud backup or sync; uninstalling deletes it (Android backup is disabled for privacy). Use **Export as JSON** to keep a copy.
- Forgotten parent PIN: clear the app's data in Android settings (this also removes progress).
- English UI only (with Marathi help text); no full Marathi UI.
