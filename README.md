<div align="center">

# Voice TTS Engine

### Self-hosted, near-commercial-quality text-to-speech for web applications.

Powered by [Kokoro-82M](https://github.com/thewh1teagle/kokoro-onnx) — currently **#1 on the [TTS Arena leaderboard](https://huggingface.co/spaces/Pendrokar/TTS-Spaces-Arena)** — with [Piper TTS](https://github.com/rhasspy/piper) as a faster lightweight fallback.

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Python 3.12+](https://img.shields.io/badge/python-3.12+-blue.svg)](https://www.python.org/downloads/)
[![Node 18+](https://img.shields.io/badge/node-18+-green.svg)](https://nodejs.org/)
[![Self-Hosted](https://img.shields.io/badge/self--hosted-yes-success)](#why-this-exists)
[![No GPU Required](https://img.shields.io/badge/GPU-not%20required-success)](#performance)
[![Network calls at runtime](https://img.shields.io/badge/external%20calls-zero-brightgreen)](SECURITY.md)
[![TTS Arena Rank](https://img.shields.io/badge/TTS%20Arena-%231%20(Kokoro)-orange)](https://huggingface.co/spaces/Pendrokar/TTS-Spaces-Arena)

[**Quick Start**](#quick-start) ·
[**Voices**](#voice-catalog) ·
[**Architecture**](#architecture) ·
[**Performance**](#performance) ·
[**Security**](SECURITY.md) ·
[**PRD**](PRD.md)

</div>

---

## Why this exists

Browser-native `speechSynthesis` sounds robotic. Commercial TTS APIs (ElevenLabs, OpenAI, Polly) deliver cinematic quality but introduce per-token cost, network latency, and — critically — send your users' text to third-party servers, which is a deal-breaker for internal tools and privacy-sensitive applications.

This package gives you **near-commercial voice quality entirely on your own infrastructure for $0**. It runs on a 4-core CPU. No GPU. No API keys. No telemetry. Drop the route handler into your Next.js app, run the install script, and you have a production TTS endpoint in 10 minutes.

> **Designed for:** AI assistants, accessibility layers, interview-coaching tools, internal training narration, sales-rep voice assistants, and any product where natural speech matters and external API calls don't.

---

## Quick start

```bash
# 1. Clone and install (Ubuntu / Debian)
git clone https://github.com/Created-by-Arthur2020/voice-tts-engine.git
cd voice-tts-engine
sudo bash scripts/install.sh

# 2. Drop the route handler into your Next.js app
cp api/tts.route.ts /your/app/app/api/tts/route.ts

# 3. Restart your app and call the endpoint
curl -X POST http://localhost:3000/api/tts \
  -H "Content-Type: application/json" \
  -d '{"text":"Hello world.","voice":"kokoro-af_bella"}' \
  -o output.wav
```

That's it. You now have an `/api/tts` endpoint serving WAV audio in 2-3 seconds per request.

For step-by-step instructions including manual install, Docker deployment, and adding new voices, see [`INSTALL.md`](INSTALL.md).

---

## Voice catalog

Eight curated voices ship by default. The full Kokoro voice bank contains 50+ voices and is already on disk after install — exposing more is a one-line config change.

| Voice key | Character | Best for |
|---|---|---|
| **`kokoro-af_bella`** | US female, warm | **Default.** AI assistant, coaching, conversational |
| `kokoro-bf_isabella` | UK female, refined | Cinematic AI assistant, premium products |
| `kokoro-bf_emma` | UK female, polished | Documentary, formal narration |
| `kokoro-af_nova` | US female, bright | Onboarding, product walkthroughs |
| `kokoro-af_heart` | US female, expressive | Mentoring, motivational |
| `kokoro-af_sky` | US female, calm | Accessibility, long-form reading |
| `kokoro-am_michael` | US male, warm | Corporate communications |
| `kokoro-bm_george` | UK male, posh | Butler/assistant character voices |
| `piper-alan` | UK male — *fast, lower fidelity* | High-throughput, latency-critical |
| `piper-ryan` | US male — *fast, lower fidelity* | Same as above |

See [`docs/voices.md`](docs/voices.md) for the full catalog and selection guide.

---

## Architecture

```mermaid
flowchart LR
    A[Browser / HTTP client] -- "POST /api/tts<br/>{text, voice}" --> B[Next.js route handler]
    B -- "validate text + voice" --> B
    B -- "spawn subprocess" --> C{Engine}
    C -- "kokoro-*" --> D[kokoro-tts.py<br/>writes /tmp/tts-uuid.wav]
    C -- "piper-*" --> E[piper -m model.onnx<br/>writes /tmp/tts-uuid.wav]
    D --> F[Read WAV<br/>return audio/wav]
    E --> F
    F --> A
```

**Why subprocess instead of in-process model loading?** Next.js Node process should not hold a 311 MB ONNX model in memory persistently. Subprocess pattern keeps the web tier lightweight and lets the OS reclaim memory between requests. For sub-second-latency use cases, see the [Roadmap](#roadmap) section about a persistent model server.

---

## Performance

Measured on a 4-core AMD EPYC VPS, no GPU, 15 GB RAM, behind nginx HTTPS.

| Engine | Text length | Latency (median) | Audio size |
|---|---|---|---|
| Kokoro | 15 words | 2.1 sec | 220 KB |
| Kokoro | 50 words | 4.3 sec | 580 KB |
| Kokoro | 100 words | 6.8 sec | 1.1 MB |
| Piper | 15 words | 1.4 sec | 180 KB |
| Piper | 50 words | 2.9 sec | 460 KB |
| Piper | 100 words | 4.2 sec | 920 KB |

**Cold start:** Kokoro loads its 311 MB ONNX model on first invocation per subprocess (~400 ms). Each request spawns a fresh subprocess so this happens every request. For consistently sub-second latency, run a persistent Python service (recommendation in `PRD.md` v1.2).

---

## How it compares

| Feature | This package | Browser `speechSynthesis` | ElevenLabs | OpenAI TTS |
|---|---|---|---|---|
| Quality (community blind tests) | High (#1 open source) | Low | Highest | High |
| Per-request cost | $0 | $0 | $0.001-0.01 | $0.015 / 1k chars |
| Privacy (text leaves server?) | No | No | Yes | Yes |
| Network calls at runtime | Zero | Zero | Required | Required |
| Voices | 50+ available, 8 curated | OS-dependent, varies | 100s + cloning | 6 |
| GPU required | No | No | N/A | N/A |
| Self-hosted | Yes | N/A | No (Enterprise tier only) | No |
| Setup time | ~10 min | 0 | 1 min API key | 1 min API key |
| Open source | MIT | N/A | No | No |

---

## Documentation

| Doc | What it covers |
|---|---|
| [**README.md**](README.md) | This file — overview, quick start, showcase |
| [**INSTALL.md**](INSTALL.md) | Step-by-step install (automated + manual + Docker) |
| [**SECURITY.md**](SECURITY.md) | Threat model, mitigations, enterprise hardening |
| [**PRD.md**](PRD.md) | Product requirements, decision log, roadmap |
| [**docs/voices.md**](docs/voices.md) | Full voice catalog + selection guide |
| [**docs/api.md**](docs/api.md) | API reference with curl/JS/Python examples |

---

## Tech stack

- **TTS engines:** [Kokoro-ONNX](https://github.com/thewh1teagle/kokoro-onnx) (Apache 2.0), [Piper TTS](https://github.com/rhasspy/piper) (MIT)
- **Inference runtime:** [ONNX Runtime](https://github.com/microsoft/onnxruntime) (MIT, by Microsoft)
- **Audio I/O:** [soundfile](https://github.com/bastibe/python-soundfile) (BSD-3-Clause)
- **Web layer:** [Next.js 16+](https://nextjs.org/) App Router, runtime: nodejs
- **Container option:** [FastAPI](https://fastapi.tiangolo.com/) + [Uvicorn](https://www.uvicorn.org/) (see `docker/Dockerfile`)

All licenses are enterprise-friendly (MIT, Apache 2.0, BSD-3-Clause). No GPL contamination. Suitable for commercial deployment.

---

## Security at a glance

Full review in [`SECURITY.md`](SECURITY.md). Highlights:

- **Zero outbound network calls** during inference. Verifiable with `strace`.
- **Command injection immune** — subprocess uses array args + stdin pipe.
- **Path traversal blocked** — voice keys validated against fixed allowlist.
- **Resource exhaustion bounded** — 4000-char text limit + 50-sec subprocess timeout + temp-file cleanup in `finally` block.
- **No voice cloning of named individuals** — all voices are model-trained from licensed datasets, no consent issues.
- **All dependencies open-source and pinnable** — quarterly `pip-audit` recommended.

> **Internal-tool ready out of the box.** For public-internet exposure, add authentication and rate limiting at the deployment layer (recommendations in `SECURITY.md`).

---

## Roadmap

| Version | Feature | Status |
|---|---|---|
| **v1.0** | Kokoro + Piper, route handler, 8 curated voices, Docker option | **Released (2026-04-25)** |
| v1.1 | Voice cloning via [Chatterbox TTS](https://github.com/resemble-ai/chatterbox) (requires GPU) | Planned |
| v1.2 | Streaming chunked-transfer audio response (reduce time-to-first-byte) | Planned |
| v1.3 | LRU cache for repeated text-voice combinations | Planned |
| v1.4 | Optional [whisper.cpp](https://github.com/ggerganov/whisper.cpp) speech-to-text companion route | Planned |
| v1.5 | Built-in rate limiting + API-key authentication middleware | Planned |
| v2.0 | Persistent model server (FastAPI + uvicorn workers) for sub-second latency | Researching |

---

## Contributing

This is a starter package extracted from a working production system. Forks and PRs welcome. Suggested contribution areas:

- Additional curated voice configurations (drop a comment in `docs/voices.md`)
- Pinned model SHA-256 hashes in `install.sh`
- Container image hardening (non-root user, health checks, signal handling)
- Integration examples for Express, FastAPI, Flask, Rails

---

## Acknowledgments

- [**hexgrad**](https://huggingface.co/hexgrad) for the Kokoro-82M model
- [**thewh1teagle**](https://github.com/thewh1teagle) for the Kokoro-ONNX runtime port
- [**Mike Hansen / rhasspy**](https://github.com/rhasspy) for Piper TTS and the voice catalog
- [**TTS Arena**](https://huggingface.co/spaces/Pendrokar/TTS-Spaces-Arena) maintainers for the open evaluation leaderboard that made the Kokoro vs ElevenLabs comparison credible

---

## License

[MIT License](LICENSE) — free for commercial use, modification, and redistribution.

Bundled and downloaded third-party components retain their own licenses (all MIT, Apache 2.0, or BSD-3-Clause). See `LICENSE` for the full attribution list.

---

<div align="center">

**Built because robotic voices in production are a choice, not a constraint.**

</div>
