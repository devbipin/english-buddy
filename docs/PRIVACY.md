# Privacy and child safety

English Buddy is built for one child at home.

- **No ads, no analytics, no tracking SDKs, no accounts.**
- **Everything is stored on the phone** (name, settings, progress, stars). Nothing is uploaded unless the parent turns on the live AI teacher. Android cloud backup is off.
- **No recordings are stored.** The microphone is used only while the mic button is active; speech is turned into text by the phone's speech service and the audio is not saved by the app. Text answers are kept only as short "mistake" entries for the parent report.
- **Parent controls** are behind a PIN (stored as a salted hash): microphone on/off, topics, AI on/off, daily AI limit, export, reset, delete all data.

## Say it in English
The child's Marathi sentence is translated **on the phone** by Google ML Kit (the translator model is downloaded once; translation runs offline). Only if the live AI teacher is enabled is the sentence sent to your backend for an AI translation (it is not logged there). Translated sentences are not saved, except a short practice record for the parent report.

## When the live AI teacher is on
Sent from the phone to **your own** English Buddy backend over HTTPS:
- session mode and phase, the child's latest answer text, the last ≤10 lines of the lesson conversation, difficulty, Marathi on/off, and a short list of practice words.
- The **child's name is replaced with `{child}`** before sending, and put back on the phone.

The backend then:
- removes anything that looks like a phone number, email or link,
- sends the lesson text to the AI provider (**Anthropic Claude** by default), whose own data policies apply,
- **does not store or log** the child's words (only counts, timings and error types),
- checks the reply for unsafe words, links and contact details, and replaces anything doubtful with a safe turn. The app checks again.

The AI is instructed never to ask for personal details (surname, school, address, phone, photos) and to steer unsafe topics back to "talk with a grown-up at home".
