# English Buddy – My Personal English Teacher

*Learn, Speak, Read & Shine!*

An Android app (Flutter) that teaches English to a Grade 2 child (about 8 years old) in Pune, with Marathi support and **Buddy**, a friendly owl teacher. It works fully offline. A live AI teacher (Claude by default) can be switched on by a parent through a small, secure backend that keeps the AI key off the phone.

> **Status:** `flutter analyze` clean, **141 Flutter tests + 21 backend tests passing** (7 Dec 2026). APKs are built automatically by GitHub Actions on every push to `main` (see Releases).

---

## What's inside

| Area | What the child gets |
|---|---|
| Home | Greeting, Buddy, today's plan, stars, streak, "continue last lesson", 10 module cards |
| Vocabulary | 518 words in 20 topics, each with Marathi meaning, picture (emoji), syllables and example sentence. 8 activities: flashcards, picture quiz, English→Marathi, listen & choose, missing letter, rearrange letters, guess the word, say the word. Favourites. Leitner spaced repetition (1/2/4/8/16 days) |
| Phonics | 7 levels: alphabet sounds, short vowels, CVC words, consonant blends, digraphs, long vowels / magic e, vowel teams + 30 sight words. Blending, first sound, word families, minimal pairs |
| Reading | 50 stories in 5 levels: word highlighting while Buddy reads, tap a word for its meaning, read-aloud check (counts recognised words; **not** a pronunciation score), comprehension questions |
| Say it in English | The child says (or types) any Marathi sentence; Buddy shows and speaks the English, then the child repeats it for a star. Translation: checked phrasebook first, then Buddy's live AI if a parent enabled it, otherwise Google ML Kit on the phone (free, offline after a one-time ~30 MB download). The screen always says which one translated |
| Speaking | 12 everyday scenarios, repeat-after-me, Marathi→English sentences, sentence building. Unclear speech gets "please say it again", never "wrong" |
| Writing | Letter tracing A–Z / a–z with tolerant checking, word tracing, free writing (self-check), spelling, dictation, fill-in-blanks, rearrange, picture writing, guided paragraph. Pencil, eraser, undo, clear, hint, submit |
| Grammar | 18 short lessons with a Marathi explanation and practice each |
| Games | 12 calm games (no timers, no penalties) |
| AI Teacher | 8 session modes; mic with waveform, repeat, slow, Marathi, hint, pause/resume, end, typing box, hands-free mode. Offline "Practice teacher" always available and clearly labelled |
| Daily plan | ~25 minutes, adapts to weak areas and words due for revision |
| Rewards | Stars, 10 badges, stickers, certificates. Earned rewards are never taken away |
| Parent dashboard | PIN-protected. Weekly/monthly charts, accuracy by area, frequent mistakes, recommendations. Settings: name, time, difficulty, Marathi, mic, voice speed, topics, AI on/off, AI daily limit. Export, reset, delete |

Design: pastel palette (#DCD2F7, #C8EFDC, #CDE8FA, #FFDAC7, #FFF1B8, #FFF9F2, text #30344A), Nunito + Noto Sans Devanagari (bundled, OFL), large tap targets, Indian English voice (en-IN) with fallback.

## Project layout

```
lib/
  core/          models, theme, database (sqflite), repositories, services
    services/ai/ teacher models, response validator, cloud client, offline teacher
  features/      one folder per module (home, vocabulary, phonics, reading, …)
  shared/        Buddy owl painter, cards, quiz/arrange/speak runners
assets/          content JSON, fonts, sound effects, (optional) phonics recordings
tool/content/    source text for all learning content + build_content.py
backend/         secure AI teacher backend (Node + TypeScript)
test/            unit and widget tests
docs/            AI setup, traceability matrix, limitations, privacy, audio guide, checklist
```

## Run the app on your computer

1. Install Flutter 3.50 or later and Android Studio (for the Android SDK). Check with `flutter doctor`.
2. In this folder: `flutter pub get`
3. Start an emulator or plug in a phone with USB debugging, then `flutter run`.

The first screen asks for the child's name (default **Ayan**) and a parent PIN.

## Tests

```
flutter analyze
flutter test                 # 141 tests: logic, content, AI client/validator, offline teacher, 68 screens, accessibility
cd backend && npm ci && npm test   # 21 tests: auth, limits, safety, Claude request/refusal/error handling
```

## Build an APK

**Debug APK (for trying on a phone):**
```
flutter build apk --debug
# output: build/app/outputs/flutter-apk/app-debug.apk
```

**Release APK (signed):**
1. Create a signing key once and keep it safe; you need the same key for every update:
   ```
   keytool -genkey -v -keystore ~/english-buddy-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias englishbuddy
   ```
2. Create `android/key.properties` (already git-ignored; never share it):
   ```
   storePassword=YOUR_STORE_PASSWORD
   keyPassword=YOUR_KEY_PASSWORD
   keyAlias=englishbuddy
   storeFile=/home/you/english-buddy-release.jks
   ```
3. Build:
   ```
   flutter build apk --release            # one APK for all phones
   flutter build apk --release --split-per-abi   # smaller APKs per CPU type
   flutter build appbundle --release      # for Google Play
   ```
   Without `key.properties` the release build uses the home signing key committed in `android/app/signing/` (chosen so GitHub builds update each other on the phone). Anyone with access to this private repo can sign builds with it, so use your own key for a Play Store release.
4. Install: `adb install build/app/outputs/flutter-apk/app-release.apk`, or copy the APK to the phone and open it (allow "install unknown apps" for the file manager).

App id: `com.englishbuddy.app`, minimum Android 6.0 (API 23).

## Live AI teacher (optional)

The app never contains an AI key. A parent runs the backend in `backend/` (on a computer or a small cloud server), and puts its HTTPS address and a device token into **Parent dashboard › Settings › Live AI teacher**. Full steps: [docs/AI_SETUP.md](docs/AI_SETUP.md). Without it, Buddy's offline Practice teacher is used and is labelled as such.

## Things that need setup or cost money

| Feature | Needs |
|---|---|
| Live AI teacher | The backend running with an Anthropic account (paid API usage) or `ant auth login`. Everything else is free and offline |
| Speech recognition (mic) | Google speech services on the phone (most Android phones have it). Some phones need an internet connection for it |
| Indian English / Marathi voice | Phone's text-to-speech engine with English (India) voice; Marathi voice optional (Settings › Text-to-speech) |
| Real phoneme recordings | Optional audio files; see [docs/ADDING_AUDIO.md](docs/ADDING_AUDIO.md) |
| Say it in English | Marathi speech recognition on the phone (Settings › Google › Voice › add Marathi), otherwise the child types. One-time ~30 MB translator download (internet). AI translation only if the live AI teacher is set up |

## More docs

- [AI setup guide](docs/AI_SETUP.md)
- [Requirements traceability matrix](docs/TRACEABILITY.md)
- [Known limitations](docs/KNOWN_LIMITATIONS.md)
- [Privacy and child safety](docs/PRIVACY.md)
- [Adding phonics recordings](docs/ADDING_AUDIO.md)
- [Development checklist](docs/DEVELOPMENT_CHECKLIST.md)

## Editing learning content

Content lives in `tool/content/` as plain text / Python lists. After editing, run `python3 tool/content/build_content.py` to regenerate `assets/content/*.json`, then `flutter test test/unit/content_test.dart`.
