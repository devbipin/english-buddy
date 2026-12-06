# Adding real phonics recordings

Text-to-speech cannot say isolated sounds like /b/ or /sh/ properly, so the app does **not** fake them. Until recordings are added, phonics buttons speak the keyword ("b as in bat"). When a recording exists, the app plays it instead, automatically.

## Where files go
`assets/audio/phonics/<id>.mp3` (mono, 44.1 kHz, ~0.5–1.5 s, normalised, no long silence).

## File ids
Ids come from `assets/content/phonics.json` (`sounds[].id`). Patterns:

| Level | Pattern | Examples |
|---|---|---|
| 1 Alphabet sounds | `l_<letter>` | `l_a.mp3`, `l_b.mp3` |
| 2 Short vowel sounds | `v_<vowel>` | `v_a.mp3` |
| 3 CVC words | (uses blending segments below) | |
| 4 Consonant blends | `b_<blend>` | `b_bl.mp3`, `b_cl.mp3` |
| 5 Digraphs | `d_<digraph>` | `d_sh.mp3`, `d_ch.mp3` |
| 6 Long vowels and magic e | `m_<vowel>` | `m_a.mp3` |
| 7 Vowel teams and sight words | `t_<team>` | `t_ai.mp3` |
| Blending segments (all levels) | `seg_<grapheme>` | `seg_c.mp3`, `seg_sh.mp3` |

List all ids: `python3 -c "import json;[print(s['id']) for l in json.load(open('assets/content/phonics.json')) for s in l['sounds']]"`

## Steps
1. Record each sound (a teacher's voice is best), trim, export as MP3.
2. Copy into `assets/audio/phonics/` (the folder is already listed in `pubspec.yaml`).
3. Rebuild the app. Missing files are fine: those sounds keep using the keyword word.

Use only recordings you made or have the rights to.
