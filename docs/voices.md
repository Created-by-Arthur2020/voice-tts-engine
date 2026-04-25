# Voice Catalog

## Kokoro voices (default engine)

The Kokoro voice bank (`/opt/kokoro-models/voices-v1.0.bin`) contains 50+ voices internally. The eight curated below are exposed by default. To enable additional voices, add an entry to `VOICES` map in `api/tts.route.ts` and to your frontend dropdown.

### English — American Female (`af_*`)

| Voice key | Character | Use case |
|---|---|---|
| `kokoro-af_bella` | Warm, mid-pitch, FRIDAY-adjacent | **Recommended default.** AI assistant voice. |
| `kokoro-af_heart` | Expressive, slightly higher pitch | Coaching, mentoring, motivational |
| `kokoro-af_nova` | Bright, friendly, energetic | Onboarding, product walkthroughs |
| `kokoro-af_sky` | Calm, even, neutral | Accessibility, narration |

### English — American Male (`am_*`)

| Voice key | Character | Use case |
|---|---|---|
| `kokoro-am_michael` | Warm, professional | Corporate communications |

### English — British Female (`bf_*`)

| Voice key | Character | Use case |
|---|---|---|
| `kokoro-bf_isabella` | Refined, polished, intelligent | FRIDAY/cinematic AI assistant |
| `kokoro-bf_emma` | Polished, neutral British accent | Documentary, reading, formal |

### English — British Male (`bm_*`)

| Voice key | Character | Use case |
|---|---|---|
| `kokoro-bm_george` | Posh, refined, authoritative | Alfred/butler-style assistant |

### Adding more Kokoro voices

The full voice ID list is at: https://github.com/thewh1teagle/kokoro-onnx#voices-and-languages

Naming convention:
- `af_*` = American female
- `am_*` = American male
- `bf_*` = British female
- `bm_*` = British male
- `ef_*` = Spanish female
- `ff_*` = French female
- `jf_*` = Japanese female
- `zf_*` = Mandarin Chinese female
- (etc.)

To enable, add an entry like:
```typescript
'kokoro-af_river': { engine: 'kokoro', voice: 'af_river' },
```

---

## Piper voices (fallback engine)

Lower fidelity than Kokoro but ~2x faster. Good for high-throughput scenarios or where latency is critical.

| Voice key | Character | Source |
|---|---|---|
| `piper-alan` | UK male, medium quality | rhasspy/piper-voices: `en_GB-alan-medium` |
| `piper-ryan` | US male, high quality | rhasspy/piper-voices: `en_US-ryan-high` |

### Adding more Piper voices

Browse the full catalog: https://huggingface.co/rhasspy/piper-voices/tree/main

Notable voices to consider:
- `en_GB-jenny_dioco-medium` — UK female, polished
- `en_GB-southern_english_female-low` — UK female, warm
- `en_US-amy-medium` — US female, conversational
- `en_US-libritts_r-medium` — multi-speaker model, very high quality
- `en_US-norman-medium` — US male, news-anchor style

Download both `.onnx` and `.onnx.json` files to `/opt/piper-voices/`, then add to the `VOICES` map.

---

## Choosing the right voice

### For interview-coaching apps
**Bella** or **Isabella** — warm but professional. Avoid bright/energetic voices (Nova) which can feel patronizing.

### For accessibility / screen-reader replacement
**Sky** — calm, neutral, low fatigue over long listening sessions.

### For corporate training narration
**Michael** or **Emma** — neutral, professional, similar to commercial e-learning voices.

### For AI assistant character voices
**Bella** (FRIDAY-adjacent) or **George** (Alfred-adjacent) — voices with character that signal "AI" without sounding robotic.

### When latency matters more than fidelity
**Alan** or **Ryan** (Piper) — synthesize ~2x faster, acceptable quality for short responses.
