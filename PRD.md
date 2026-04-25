# PRD — Self-Hosted Voice TTS Engine

**Author:** Arthur Choe
**Status:** Implemented (v1.0)
**Last updated:** 2026-04-25

---

## 1. Problem statement

Modern web applications increasingly require voice output: AI assistants, accessibility features, interview-coaching tools, in-product narration, and voice notifications. The default `speechSynthesis` API in browsers produces noticeably robotic voices that erode user trust and engagement. Commercial alternatives (ElevenLabs, OpenAI TTS, Amazon Polly) deliver excellent quality but introduce per-token cost, network latency, and — critically — send arbitrary user text to third-party servers, which is incompatible with internal-tool privacy requirements at most enterprises.

## 2. Objectives

- **Quality:** Voice output should be indistinguishable from low-mid commercial TTS to a casual listener.
- **Privacy:** No text or audio leaves the host server during inference.
- **Cost:** Zero per-request cost. One-time hardware cost only.
- **Latency:** Round-trip from request to first audio byte under 4 seconds on commodity CPU.
- **Portability:** One install script, runs on Ubuntu/Debian VPS or container, no GPU required.
- **Compliance:** All licenses MIT; auditable open-source dependencies.

## 3. Non-goals

- Real-time conversational TTS (sub-200ms latency requires GPU and a different model class).
- Voice cloning of specific named individuals (raises legal and consent concerns; out of scope).
- Music or sound-effect generation.
- Speech-to-text (use `whisper.cpp` or browser `webkitSpeechRecognition` separately).

## 4. Users and use cases

| User | Use case | Voice example |
|---|---|---|
| **Interview coaching app** | Spoken feedback to candidate | Kokoro Bella (warm female) |
| **Accessibility layer** | Screen-reader replacement | Kokoro Sky (calm) |
| **Internal training tool** | Narrate compliance modules | Kokoro Michael (US male) |
| **Sales-rep assistant** | Read CRM context aloud | Kokoro George (UK male) |
| **Product walkthrough** | Onboarding narration | Kokoro Heart (expressive) |

## 5. Architecture

A thin Next.js App Router route handler at `/api/tts` accepts `{ text, voice }`, dispatches to either Kokoro (default) or Piper (legacy/fallback) via `child_process.spawn`, reads the resulting WAV from a UUID-named temp file, and streams it back as `audio/wav`. Both engines run as Python (Kokoro) or native (Piper) subprocesses entirely on the host.

### Request flow

1. Client POSTs `{ text: "...", voice: "kokoro-af_bella" }` to `/api/tts`.
2. Server validates: text length ≤ 4000 chars, voice key in allowlist.
3. Server spawns subprocess with array args (no shell), pipes text to stdin.
4. Subprocess writes WAV to `/tmp/tts-<uuid>.wav`.
5. Server reads WAV, returns it with `Content-Type: audio/wav`.
6. Server unlinks temp file.

### Engines

- **Kokoro-82M** (default): 82 million-parameter neural TTS, MIT license, ranked #1 on TTS Arena (Jan 2026), beat XTTS-v2 (467M) and MetaVoice (1.2B) in blind preference tests.
- **Piper TTS** (fallback): faster but lower-fidelity, useful for high-throughput or low-latency use cases.

## 6. Functional requirements

### FR-1: Voice selection
Client passes a `voice` field. Server maintains an allowlist mapping voice keys to engine + model. Unknown voice keys return HTTP 400.

### FR-2: Text limits
Reject requests with empty text or text > 4000 characters. Return HTTP 400 with descriptive error.

### FR-3: Timeout protection
Subprocess execution capped at 50 seconds. Killed and HTTP 500 returned if exceeded.

### FR-4: Cleanup
Temp files unlinked after response sent, even on error.

### FR-5: Voice catalog
Out-of-box catalog: 8 Kokoro voices (Bella, Isabella, Emma, Nova, Heart, Sky, Michael, George) + 2 Piper voices (Alan, Ryan). Adding a new voice requires only a config entry; the Kokoro voice bank already contains 50+ voices internally.

## 7. Non-functional requirements

### NFR-1: Performance
- Synthesis time: ≤ 3 seconds for ≤ 50-word responses on 4-core CPU.
- Concurrent requests: tested up to 4 parallel without degradation. Beyond that, queue at the application layer.

### NFR-2: Privacy
- Zero outbound network traffic during inference.
- No logging of request text by default. Errors log only the first 500 chars of stderr.

### NFR-3: Security
- Subprocess spawned with array args (no shell interpretation) — immune to command injection.
- Text passed via stdin pipe — not as command-line argument.
- Voice key validated against fixed allowlist before spawning subprocess.
- See `SECURITY.md` for full review.

### NFR-4: Observability
- All errors logged to stderr with engine name and exit code.
- Recommended: add request rate limiting and monitoring at the proxy/middleware layer.

### NFR-5: Compliance
- All dependencies MIT-licensed (Kokoro: Apache 2.0 model, MIT package wrapper; Piper: MIT; ONNX Runtime: MIT).
- No copyrighted voice characters cloned. All voices are model-trained from licensed datasets.

## 8. Success metrics

| Metric | Target | How measured |
|---|---|---|
| User-reported voice quality | "Sounds human" or better | Internal A/B vs `speechSynthesis` |
| Median response latency | < 3 sec | Server logs |
| 99th percentile latency | < 6 sec | Server logs |
| Synthesis failures | < 0.1% of requests | Server logs |
| External network calls | 0 | Network monitoring |

## 9. Risks and mitigations

| Risk | Mitigation |
|---|---|
| Long input text causing memory spike | 4000-char limit + 50-sec subprocess timeout |
| Disk fill from temp files | UUID names + `finally`-block unlink + `/tmp` is tmpfs on most systems |
| Model files corrupted on download | Recommended: pin SHA-256 of model files in `install.sh` |
| Concurrent requests overload CPU | Application-layer queue / rate limiter (not in this package) |
| Dependency drift | All Python deps in isolated venv at `/opt/piper-venv`; pinning recommended |

## 10. Future enhancements

- **v1.1:** Voice cloning via Chatterbox TTS (requires GPU for acceptable latency).
- **v1.2:** Streaming audio response (chunked transfer) to reduce time-to-first-byte.
- **v1.3:** Caching of repeated text-voice combinations (in-memory LRU).
- **v1.4:** Optional Whisper-based speech-to-text companion route.
- **v1.5:** Rate limiting and API-key authentication built in.

## 11. Decision log

- **Why Kokoro over Chatterbox:** Chatterbox produces voice cloning but takes 10-15 sec on CPU. Kokoro hits 2-3 sec with comparable single-voice quality. Chosen for live-interaction use cases.
- **Why subprocess over in-process model loading:** Next.js Node process should not hold a 311 MB ONNX model in memory persistently. Subprocess pattern keeps the web tier lightweight and lets the OS reclaim memory between requests.
- **Why temp files over stdout streaming:** Piper's `wave` module requires a seekable file handle. Standardizing on temp files for both engines simplifies the route handler.
- **Why MIT-only deps:** Enterprise compliance teams accept MIT/Apache 2.0 without legal review. GPL-licensed alternatives (Coqui TTS via Mozilla TTS) would have triggered a longer review cycle.
