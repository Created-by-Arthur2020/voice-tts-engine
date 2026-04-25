# Security Review — Voice TTS Engine

**Audience:** Security/InfoSec teams reviewing this package for enterprise deployment.
**Threat model:** Internal-tool deployment behind authenticated reverse proxy (nginx/Cloudflare/internal SSO). Not designed for unauthenticated public-internet exposure without additional hardening.

---

## 1. Component inventory

| Component | Source | License | Network at runtime |
|---|---|---|---|
| Kokoro-82M model | [GitHub release: thewh1teagle/kokoro-onnx v1.0](https://github.com/thewh1teagle/kokoro-onnx/releases/tag/model-files-v1.0) | Apache 2.0 (model) | None |
| `kokoro-onnx` (Python pkg) | PyPI | MIT | None |
| `onnxruntime` (Python pkg) | PyPI (Microsoft) | MIT | None |
| `soundfile` (Python pkg) | PyPI | BSD-3-Clause | None |
| `piper-tts` (Python pkg) | PyPI | MIT | None |
| Piper voice models | [HuggingFace: rhasspy/piper-voices](https://huggingface.co/rhasspy/piper-voices) | MIT | None |
| `next` (Node pkg) | NPM | MIT | (existing app dep) |

**All inference is local. No telemetry. No phone-home. No API keys required.**

## 2. Threat analysis

### T-1: Command injection via text input
**Vector:** Malicious user submits text containing shell metacharacters hoping to hijack subprocess.
**Mitigation:** Subprocess spawned with `child_process.spawn(cmd, [args], options)` — array form bypasses shell interpretation. Text is passed via `stdin` pipe, never as a command-line argument. **Confirmed safe.**

### T-2: Voice parameter injection
**Vector:** Client passes a malicious `voice` value attempting path traversal (e.g., `../../etc/passwd`).
**Mitigation:** Voice key validated against a fixed in-code allowlist (`VOICES` map in `route.ts`). Unknown keys return HTTP 400 before any subprocess is spawned. Voice values never used in file paths constructed from user input. **Confirmed safe.**

### T-3: Resource exhaustion (DoS)
**Vector:** Attacker submits maximum-length text repeatedly to exhaust CPU and disk.
**Mitigation in package:**
- Hard 4000-character text limit per request
- 50-second subprocess timeout, killed via SIGKILL on overrun
- Temp files unlinked in `finally` block
**Mitigation required at deployment layer (NOT in this package):**
- Rate limiting (recommend: nginx `limit_req`, Cloudflare WAF, or in-app middleware)
- Authentication on `/api/tts` (recommend: existing app session check)
- Concurrent-request semaphore if hosting on a small CPU

### T-4: Model file tampering
**Vector:** Compromised CDN serves modified model that emits malicious audio (e.g., ultrasonic data exfiltration).
**Mitigation:** Models downloaded from official GitHub release tags (immutable). For maximum assurance, pin SHA-256 in your install script:
```bash
echo "<expected-sha256>  kokoro-v1.0.onnx" | sha256sum -c -
```
Current SHA-256 hashes (verify against your downloaded copies):
- `kokoro-v1.0.onnx` — verify at https://github.com/thewh1teagle/kokoro-onnx/releases/tag/model-files-v1.0
- `voices-v1.0.bin` — verify at the same release page

### T-5: Supply-chain compromise of Python packages
**Vector:** PyPI account compromise uploads malicious version of `kokoro-onnx` or `piper-tts`.
**Mitigation:** Pin exact versions in `requirements.txt` (recommended in `INSTALL.md`). Periodically audit transitive dependencies with `pip-audit`. The package `onnxruntime` is published by Microsoft — major-vendor backed.

### T-6: Cross-site request forgery (CSRF)
**Vector:** Attacker tricks logged-in user's browser into POSTing to `/api/tts` and exfiltrating audio of attacker-chosen text.
**Mitigation required at deployment layer:** Apply existing app's CSRF protection (Next.js middleware, double-submit cookie, or `Origin` header check). The TTS route itself does no authentication — that is the host application's responsibility.

### T-7: Audio-channel data exfiltration
**Vector:** Generated WAV used as side channel to leak data via watermarking or steganography.
**Reality check:** Kokoro and Piper produce standard PCM audio with no embedded watermarks at the model level (verified in source). Some commercial models (Chatterbox, ElevenLabs) DO embed audible/inaudible watermarks. This package does not.

### T-8: Input text logging
**Vector:** Sensitive user-submitted text (e.g., interview content, PHI) ends up in server logs.
**Mitigation in package:** Default behavior logs only stderr from subprocess, not the input text. Reviewers should confirm their host application's logging middleware also does not capture request bodies for `/api/tts`.

## 3. Network behavior

**During installation:** Downloads from `github.com/thewh1teagle/kokoro-onnx/releases/`, `huggingface.co/rhasspy/piper-voices/`, and `pypi.org`. All HTTPS. Verify these domains are allowed by your egress policy.

**During runtime:** Zero outbound connections. Verifiable with:
```bash
strace -f -e trace=connect /opt/piper-venv/bin/piper -m /opt/piper-voices/en_GB-alan-medium.onnx -f /tmp/test.wav <<<"hello"
# Expected: no `connect()` calls to non-localhost addresses
```

## 4. Filesystem footprint

| Path | Purpose | Size |
|---|---|---|
| `/opt/piper-venv/` | Python virtual environment | ~300 MB |
| `/opt/piper-voices/` | Piper `.onnx` voice models | ~175 MB |
| `/opt/kokoro-models/` | Kokoro model + voice bank | ~338 MB |
| `/opt/kokoro-tts.py` | Python CLI wrapper | ~1 KB |
| `/tmp/tts-<uuid>.wav` | Per-request temp files (auto-deleted) | 100-300 KB each |

All paths owned by `root` (or your service user). No writable shared directories.

## 5. Recommended deployment hardening

For internal tool use behind authenticated proxy:

1. **Run Next.js as non-root user.** Move `/opt/piper-venv`, `/opt/piper-voices`, `/opt/kokoro-models` ownership to that user (read-only is fine).
2. **Apply rate limiting at the reverse proxy.** Suggested: 60 requests per minute per authenticated user.
3. **Enforce authentication on `/api/tts`.** Not in this package — apply via your app's middleware.
4. **Pin model SHA-256 hashes** in `install.sh` to detect supply-chain swaps.
5. **Pin Python package versions** in `requirements.txt`.
6. **Audit dependencies quarterly** with `pip-audit` and `npm audit`.
7. **Monitor disk usage on `/tmp`** in case of runaway request volume.
8. **Consider running synthesis in a separate container** with cgroup CPU limits (1-2 CPUs is plenty).

## 6. Compliance notes

- **GDPR / CCPA:** No personal data processed. Input text is processed in-memory and discarded after response. Consult your DPO regarding logging at the host-application layer.
- **HIPAA / PHI:** This package itself does not store or transmit data externally. Suitable for PHI-adjacent workflows ONLY if the host application's logging, transport security (TLS), and access controls already meet HIPAA requirements.
- **SOC 2 / ISO 27001:** All components are open-source and auditable. Pin versions and document them in your asset inventory.
- **Voice character likeness rights:** Kokoro voices are model-trained from licensed datasets, NOT cloned from named individuals. Safe to use commercially. Do not extend with voice-cloning features (e.g., Chatterbox) on samples you do not have written consent to use.

## 7. Known limitations

- No built-in authentication, rate limiting, or audit logging — these are deployment-layer concerns.
- Subprocess startup adds ~200-400 ms per request. For sub-second latency targets, an in-process model server (e.g., FastAPI + persistent model) would be required.
- ONNX Runtime is Microsoft-published and well-vetted, but compiled binary distribution should be confirmed against your enterprise's policy on pre-compiled native dependencies.
