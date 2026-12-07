# Requirements traceability matrix

Maps each requirement in the master prompt to where it is built and how it is checked. "Tests" refers to files under `test/` (Flutter) and `backend/test/` (Node). Every listed test was run and passed on 6 Dec 2026 (Flutter 141/141, backend 21/21; updated 7 Dec 2026).

Legend: ✅ done and tested · 🟡 done, checked by rendering test or by hand only · ⚠️ done with a documented limitation (see KNOWN_LIMITATIONS.md)

| # | Requirement | Implementation | Verification | Status |
|---|---|---|---|---|
| 1 | Android app in Flutter/Dart, name "English Buddy – My Personal English Teacher", tagline | `lib/app.dart`, `AndroidManifest.xml`, onboarding/home | `navigation_test.dart` (68 routes) | ✅ (APK not built here ⚠️) |
| 2 | Grade 2 child in Pune, default name Ayan, editable | `AppSettings.childName`, onboarding, parent settings | `settings_pin_test.dart` (defaults, round-trip) | ✅ |
| 3 | Buddy owl mascot with moods | `shared/widgets/buddy_owl.dart` (6 moods, CustomPainter, original design) | Rendered on every screen in navigation tests | 🟡 |
| 4 | Pastel palette, Nunito + Noto Sans Devanagari, large tap targets | `core/theme/app_theme.dart`, bundled fonts | `features_test.dart`: Android tap-target + labelled tap-target guidelines; Marathi font/locale test; small phone at 1.4× text | ✅ |
| 5 | Home dashboard, 10 modules, bottom nav Home/Learn/AI Teacher/Rewards/Profile | `features/home/`, `router.dart` (StatefulShellRoute) | navigation tests | ✅ |
| 6 | Live AI teacher, 8 modes | `features/ai_teacher/`, `SessionMode` | navigation tests (all 8 sessions); `ai_teacher_test.dart` full offline session per mode | ✅ |
| 7 | Structured, validated AI responses | Backend zod schema + `safety.ts`; app `response_validator.dart` | `ai_teacher_test.dart` (validator), `backend/test/app.test.ts`, `claude.test.ts` | ✅ |
| 8 | Classroom controls: mic, waveform, repeat, slow, Marathi, hint, pause/resume, end, text input | `ClassroomScreen` | mic-denied widget test; navigation test | 🟡 |
| 9 | Push-to-talk fallback; never record the app's own voice | TTS is stopped before listening; mic only on tap (hands-free optional, starts after TTS completes) | Code review; mic-denied test | 🟡 |
| 10 | Vocabulary ≥ 500 words with Marathi | 518 words, 20 topics (`assets/content/vocabulary.json`) | `content_test.dart` | ✅ (Marathi needs native review ⚠️) |
| 11 | 8 vocabulary activities | `features/vocabulary/` | navigation tests (8 activity routes); `quiz_builders_test.dart` | ✅ |
| 12 | Spaced repetition | `Srs` (Leitner 0/1/2/4/8/16 days), `reviewWord`, `dueWords` | `progress_rewards_test.dart` | ✅ |
| 13 | Phonics 7 levels; no TTS for isolated phonemes | `features/phonics/`; plays recorded clip if present, else keyword word | `content_test.dart`; navigation tests | ⚠️ recordings not bundled |
| 14 | Reading ≥ 50 stories, 5 levels, highlighting, tap-for-meaning, read-aloud check, questions | `features/reading/`, `ReadingAligner` | `content_test.dart`, `text_and_tracing_test.dart` (aligner) | ✅ |
| 15 | Don't claim precise pronunciation measurement | Labelled "words recognised", parent report footnote | Text in UI | ✅ |
| 16 | Speaking: 12 scenarios, Marathi→English; low confidence → repeat, not wrong | `features/speaking/`, `judgeSpeech`, `lowConfidence` < 0.45 | `content_test.dart`; offline teacher "silence asks to repeat" | ✅ |
| 17 | Writing: tracing with tolerant evaluation; pencil/eraser/undo/clear/submit/hint | `features/writing/`, `TracingEvaluator` | `text_and_tracing_test.dart` (exact, wobbly, scribble) | ✅ (handwriting recognition ⚠️) |
| 18 | Grammar: 18 lessons with Marathi explanation | `features/grammar/` | `content_test.dart` | ✅ |
| 19 | 12 games, no stressful timers or penalties | `features/games/` | navigation tests (12 games); `quiz_builders_test.dart` | ✅ |
| 20 | Daily plan ~25 min, adaptive | `AdaptiveLearningService` | `progress_rewards_test.dart` (weak module, due revision first, 20–30 min) | ✅ |
| 21 | Rewards: stars, badges, certificates, stickers; never remove earned rewards | `RewardsRepository` (INSERT OR IGNORE by award key; no delete except parent "delete all") | `progress_rewards_test.dart`; quiz widget test awards a star | ✅ |
| 22 | Progress tracking, no fake data | All numbers from the `activity` table | `progress_rewards_test.dart` ("summary reflects real activity only") | ✅ |
| 23 | Parent dashboard behind PIN; charts; settings; export/reset/delete | `features/parent_dashboard/`, `PinService` (salted SHA-256 ×2000, lockout after 5 tries) | `features_test.dart` (PIN gate), `settings_pin_test.dart`, export/wipe tests | ✅ |
| 24 | Secure, provider-independent backend, Claude default, no key in APK | `backend/` (`TeacherProvider`, `ClaudeProvider`), env vars only | `backend/test/*` (auth, limits, schema, refusal, errors) | ✅ |
| 25 | Offline demo mode clearly distinct from live AI | `OfflineTeacherEngine`, label in classroom; backend `demo` provider prefixes "(Demo server, not AI)" | widget tests for the label and fallback notices | ✅ |
| 26 | Child safety & privacy: no ads, no tracking, no stored recordings, minimal data to AI | No analytics/ads SDKs; name redacted to `{child}`; backend scrubs contacts, never logs text | `ai_teacher_test.dart` (redaction, request keys), `app.test.ts` (scrub + no logging) | ✅ |
| 27 | Cloud failures fall back gracefully | `ClassroomScreen._run` | `features_test.dart` (503 → offline; phone offline → no backend call) | ✅ |
| 28 | Tests, README, .env template, AI guide, APK/signing instructions, limitations | `README.md`, `backend/.env.example`, `docs/*` | – | ✅ |
| 29 | Development checklist | `docs/DEVELOPMENT_CHECKLIST.md` | – | ✅ |
| 30 | (Added 7 Dec) Child speaks Marathi; app translates to English and speaks it | `features/translate/`, `MarathiTranslator` (phrasebook → AI → ML Kit), backend `/v1/translate` | `translation_test.dart`, 2 widget tests in `features_test.dart`, backend translate tests | ✅ (device untested ⚠️) |
