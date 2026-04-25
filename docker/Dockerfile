# Optional: containerized TTS engine.
# Builds a standalone HTTP service exposing /tts on port 8088.
# Use this if you don't want to install on the host directly,
# or if your enterprise policy prefers immutable container images.
#
# Build: docker build -t voice-tts:1.0 -f docker/Dockerfile .
# Run:   docker run -p 8088:8088 --rm voice-tts:1.0
# Test:  curl -X POST http://localhost:8088/tts -H "Content-Type: application/json" \
#          -d '{"text":"hello","voice":"kokoro-af_bella"}' -o out.wav

FROM python:3.12-slim

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
      curl ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# Install TTS engines + a tiny FastAPI wrapper.
RUN pip install --no-cache-dir \
      piper-tts \
      kokoro-onnx \
      soundfile \
      fastapi \
      uvicorn[standard]

# Download Kokoro model files at build time so container is self-contained.
RUN mkdir -p /opt/kokoro-models /opt/piper-voices && \
    curl -fsSL -o /opt/kokoro-models/kokoro-v1.0.onnx \
      https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/kokoro-v1.0.onnx && \
    curl -fsSL -o /opt/kokoro-models/voices-v1.0.bin \
      https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/voices-v1.0.bin && \
    curl -fsSL -o /opt/piper-voices/en_GB-alan-medium.onnx \
      https://huggingface.co/rhasspy/piper-voices/resolve/main/en/en_GB/alan/medium/en_GB-alan-medium.onnx && \
    curl -fsSL -o /opt/piper-voices/en_GB-alan-medium.onnx.json \
      https://huggingface.co/rhasspy/piper-voices/resolve/main/en/en_GB/alan/medium/en_GB-alan-medium.onnx.json

# Minimal FastAPI server.
COPY <<'PY' /app/server.py
import io
import soundfile as sf
from fastapi import FastAPI, HTTPException
from fastapi.responses import StreamingResponse
from pydantic import BaseModel
from kokoro_onnx import Kokoro

KOKORO = Kokoro("/opt/kokoro-models/kokoro-v1.0.onnx", "/opt/kokoro-models/voices-v1.0.bin")

VOICES = {
    "kokoro-af_bella":    "af_bella",
    "kokoro-bf_isabella": "bf_isabella",
    "kokoro-bf_emma":     "bf_emma",
    "kokoro-af_nova":     "af_nova",
    "kokoro-af_heart":    "af_heart",
    "kokoro-af_sky":      "af_sky",
    "kokoro-am_michael":  "am_michael",
    "kokoro-bm_george":   "bm_george",
}

class TTSRequest(BaseModel):
    text: str
    voice: str = "kokoro-af_bella"

app = FastAPI()

@app.post("/tts")
def tts(req: TTSRequest):
    text = req.text.strip()
    if not text:
        raise HTTPException(400, "text required")
    if len(text) > 4000:
        raise HTTPException(400, "text too long (max 4000 chars)")
    if req.voice not in VOICES:
        raise HTTPException(400, f"unknown voice: {req.voice}")
    samples, sr = KOKORO.create(text, voice=VOICES[req.voice], speed=1.0, lang="en-us")
    buf = io.BytesIO()
    sf.write(buf, samples, sr, format="WAV", subtype="PCM_16")
    buf.seek(0)
    return StreamingResponse(buf, media_type="audio/wav")

@app.get("/health")
def health():
    return {"status": "ok"}
PY

WORKDIR /app

EXPOSE 8088

CMD ["uvicorn", "server:app", "--host", "0.0.0.0", "--port", "8088", "--workers", "1"]
