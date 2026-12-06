# Development checklist

Status as of 6 December 2026. ✅ done · 🟡 done, needs a device check · ⬜ not done

## Phase 1 – Foundation
- ✅ Flutter project, Riverpod state, go_router navigation, SQLite storage
- ✅ Theme: pastel palette, Nunito + Noto Sans Devanagari (bundled, OFL)
- ✅ Buddy owl (original CustomPainter, 6 moods)
- ✅ Onboarding (child name, parent PIN), home dashboard, bottom navigation
- ✅ Android config: app id, permissions (internet, mic, network state, Bluetooth for headsets), no backup, HTTPS only
- 🟡 Build APK on a machine with the Android SDK

## Phase 2 – Core learning
- ✅ Vocabulary: 518 words / 20 topics, 8 activities, favourites, spaced repetition
- ✅ Phonics: 7 levels, blending, first sound, families, minimal pairs, sight words
- ✅ Reading: 50 stories / 5 levels, highlighting, tap-for-meaning, read-aloud check, questions
- ✅ Speaking: 12 scenarios, repeat, Marathi→English, sentence building
- ✅ Writing: tracing A–Z/a–z/words, free writing, spelling, dictation, blanks, rearrange, picture, paragraph
- ✅ Grammar: 18 lessons with Marathi explanations and practice
- ⬜ Native-speaker review of Marathi content
- ⬜ Phoneme recordings (optional; see ADDING_AUDIO.md)

## Phase 3 – AI teacher
- ✅ Classroom UI: mic, waveform, repeat, slow, Marathi, hint, pause/resume, end, typing, hands-free
- ✅ Offline Practice teacher (8 modes, adaptive level, revision ending)
- ✅ Cloud client with redaction, validation and graceful fallback
- ✅ Backend: Claude provider, structured output, safety filter, refusal fallback, device tokens, rate/daily limits, demo provider
- ⬜ First live test against Claude with a real key
- 🟡 Speech recognition and TTS on a real phone

## Phase 4 – Motivation and adaptation
- ✅ 12 games, daily challenge, ~25-minute adaptive daily plan
- ✅ Stars (idempotent), 10 badges, stickers, certificates

## Phase 5 – Parent dashboard
- ✅ PIN gate with lockout; weekly/monthly reports, chart, accuracy, mistakes, recommendations
- ✅ Settings, AI configuration, export JSON, reset progress, delete all data

## Phase 6 – Quality and docs
- ✅ 131 Flutter tests (unit, content, AI, 68-screen render test, accessibility, large text) – passing
- ✅ 16 backend tests – passing
- ✅ `flutter analyze`: no issues
- ✅ README, AI setup guide, traceability matrix, known limitations, privacy, audio guide
- ⬜ Manual test pass on a real Android phone (Grade 2 child user test)
