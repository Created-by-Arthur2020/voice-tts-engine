# Installation Guide

**Target:** Ubuntu 22.04 / 24.04 (or Debian 12+). Other distros may require minor adjustments.
**Time:** ~10 minutes (mostly model download).
**Privilege:** `sudo` required for `apt install` and `/opt` writes.

---

## Option A — Automated (recommended)

```bash
git clone <your-repo-url> voice-tts-package
cd voice-tts-package
sudo bash scripts/install.sh
```

The script handles steps 1-5 below. Skip to step 6 to wire it into your Next.js app.

---

## Option B — Manual install

### 1. System dependencies

```bash
sudo apt update
sudo apt install -y python3 python3-venv curl
```

### 2. Create isolated Python environment

```bash
sudo python3 -m venv /opt/piper-venv
```

This isolates TTS dependencies from system Python. Required on Debian 12+ which enforces PEP 668 (externally-managed-environment).

### 3. Install Python packages

```bash
sudo /opt/piper-venv/bin/pip install \
  piper-tts \
  kokoro-onnx \
  soundfile
```

For reproducible builds, pin versions:

```bash
sudo /opt/piper-venv/bin/pip install \
  piper-tts==1.2.0 \
  kokoro-onnx==0.4.9 \
  soundfile==0.13.1
```

(Adjust to current latest — check PyPI.)

### 4. Download Kokoro model + voice bank

```bash
sudo mkdir -p /opt/kokoro-models
cd /opt/kokoro-models
sudo curl -fsSL -o kokoro-v1.0.onnx \
  "https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/kokoro-v1.0.onnx"
sudo curl -fsSL -o voices-v1.0.bin \
  "https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/voices-v1.0.bin"
```

**Optional but recommended — verify checksums:**

```bash
# Compare against the hashes published on the GitHub release page:
# https://github.com/thewh1teagle/kokoro-onnx/releases/tag/model-files-v1.0
sha256sum kokoro-v1.0.onnx voices-v1.0.bin
```

### 5. Download Piper voices (optional — for fallback engine)

```bash
sudo mkdir -p /opt/piper-voices
cd /opt/piper-voices
sudo curl -fsSL -o en_GB-alan-medium.onnx \
  "https://huggingface.co/rhasspy/piper-voices/resolve/main/en/en_GB/alan/medium/en_GB-alan-medium.onnx"
sudo curl -fsSL -o en_GB-alan-medium.onnx.json \
  "https://huggingface.co/rhasspy/piper-voices/resolve/main/en/en_GB/alan/medium/en_GB-alan-medium.onnx.json"
sudo curl -fsSL -o en_US-ryan-high.onnx \
  "https://huggingface.co/rhasspy/piper-voices/resolve/main/en/en_US/ryan/high/en_US-ryan-high.onnx"
sudo curl -fsSL -o en_US-ryan-high.onnx.json \
  "https://huggingface.co/rhasspy/piper-voices/resolve/main/en/en_US/ryan/high/en_US-ryan-high.onnx.json"
```

Browse the full Piper voice catalog at: https://huggingface.co/rhasspy/piper-voices/tree/main

### 6. Install the Kokoro CLI wrapper

```bash
sudo cp scripts/kokoro-tts.py /opt/kokoro-tts.py
sudo chmod +x /opt/kokoro-tts.py
```

### 7. Smoke test

```bash
# Test Piper
echo "Hello from Piper." | /opt/piper-venv/bin/piper \
  -m /opt/piper-voices/en_GB-alan-medium.onnx \
  -f /tmp/test-piper.wav
file /tmp/test-piper.wav
# Expected: RIFF (little-endian) data, WAVE audio, ...

# Test Kokoro
echo "Hello from Kokoro." | /opt/kokoro-tts.py af_bella /tmp/test-kokoro.wav
file /tmp/test-kokoro.wav
# Expected: RIFF (little-endian) data, WAVE audio, ...
```

If both tests produce valid WAV files, the engines are installed correctly.

### 8. Wire into your Next.js app

Copy the route handler:

```bash
mkdir -p /your/app/app/api/tts
cp api/tts.route.ts /your/app/app/api/tts/route.ts
```

Verify the constants at the top of `route.ts` match your install paths (default `/opt/piper-venv/bin/piper`, `/opt/kokoro-tts.py`, etc.).

Rebuild and restart Next.js:

```bash
cd /your/app
npm run build
# Restart however your app is managed (pm2, systemd, Docker, etc.)
```

### 9. Verify the endpoint

```bash
curl -X POST http://localhost:3000/api/tts \
  -H "Content-Type: application/json" \
  -d '{"text":"Hello world.","voice":"kokoro-af_bella"}' \
  -o /tmp/test-api.wav

file /tmp/test-api.wav
# Expected: RIFF (little-endian) data, WAVE audio, ...
```

### 10. Wire up the frontend

See `client/voice-integration.html` for a minimal drop-in example. Key snippet:

```javascript
async function speak(text, voice = 'kokoro-af_bella') {
  const res = await fetch('/api/tts', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ text, voice }),
  })
  const blob = await res.blob()
  const audio = new Audio(URL.createObjectURL(blob))
  await audio.play()
}
```

---

## Adding more Kokoro voices

The Kokoro voice bank already contains 50+ voices internally — no additional download required. To expose a new voice:

1. Find the voice ID in the [Kokoro voice list](https://github.com/thewh1teagle/kokoro-onnx#voices-and-languages).
2. Add an entry to the `VOICES` map in `api/tts.route.ts`:

```typescript
'kokoro-af_river': { engine: 'kokoro', voice: 'af_river' },
```

3. Add an entry to your frontend voice dropdown.
4. Rebuild and restart.

---

## Adding more Piper voices

1. Browse https://huggingface.co/rhasspy/piper-voices/tree/main.
2. Download both `<voice>.onnx` and `<voice>.onnx.json` to `/opt/piper-voices/`.
3. Add an entry to `VOICES` map referencing the new model path.
4. Rebuild and restart.

---

## Uninstall

```bash
sudo rm -rf /opt/piper-venv /opt/piper-voices /opt/kokoro-models /opt/kokoro-tts.py
# Remove your app's /api/tts route directory.
# Rebuild your Next.js app.
```

---

## Troubleshooting

**`OSError: [Errno 6] No such device or address: '/dev/stdout'`**
Piper requires a real seekable file. Always use `-f /tmp/output.wav`, never `-f /dev/stdout`. The provided `route.ts` does this correctly.

**`HTTP 500 — synthesis failed`**
Check the Next.js server logs for the subprocess stderr. Most common cause: model file path wrong, or Python venv path wrong. Verify constants at the top of `route.ts`.

**Slow first request after restart**
Kokoro loads its 311 MB model on first invocation per subprocess. Each request spawns a fresh subprocess so the cold-start happens every time. If you need consistently fast latency, consider running a persistent Python service (FastAPI + uvicorn) and have the Next.js route make HTTP calls to it instead of spawning subprocesses.

**Audio plays in browser but sounds clipped**
Ensure your client is requesting `Content-Type: audio/wav` and using `new Audio()` rather than the `AudioContext` API for simplicity.
