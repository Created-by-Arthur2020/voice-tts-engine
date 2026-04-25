#!/usr/bin/env bash
# Voice TTS Engine — automated installer for Ubuntu/Debian.
# Installs Kokoro + Piper TTS with isolated Python venv.
# Idempotent: safe to re-run.
#
# Usage: sudo bash scripts/install.sh

set -euo pipefail

# ── Configuration ──────────────────────────────────────────────────
VENV_PATH="/opt/piper-venv"
PIPER_VOICES_DIR="/opt/piper-voices"
KOKORO_MODELS_DIR="/opt/kokoro-models"
KOKORO_WRAPPER="/opt/kokoro-tts.py"

KOKORO_RELEASE_URL="https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0"
PIPER_VOICES_URL="https://huggingface.co/rhasspy/piper-voices/resolve/main"

# Pin package versions for reproducibility (update as needed).
PIP_PIPER="piper-tts"
PIP_KOKORO="kokoro-onnx"
PIP_SOUNDFILE="soundfile"

# Default Piper voices to install (extend as needed).
PIPER_VOICES=(
  "en/en_GB/alan/medium/en_GB-alan-medium"
  "en/en_US/ryan/high/en_US-ryan-high"
)

# ── Helpers ────────────────────────────────────────────────────────
log() { printf "\033[1;36m[install]\033[0m %s\n" "$*"; }
err() { printf "\033[1;31m[install]\033[0m %s\n" "$*" >&2; }

require_root() {
  if [[ $EUID -ne 0 ]]; then
    err "This script must be run with sudo or as root."
    exit 1
  fi
}

# ── Steps ──────────────────────────────────────────────────────────

require_root

log "1/7  Installing system dependencies..."
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq python3 python3-venv curl ca-certificates >/dev/null

log "2/7  Creating Python virtual environment at ${VENV_PATH}..."
if [[ ! -d "${VENV_PATH}" ]]; then
  python3 -m venv "${VENV_PATH}"
fi

log "3/7  Installing Python packages (this can take 1-2 minutes)..."
"${VENV_PATH}/bin/pip" install --quiet --upgrade pip
"${VENV_PATH}/bin/pip" install --quiet "${PIP_PIPER}" "${PIP_KOKORO}" "${PIP_SOUNDFILE}"

log "4/7  Downloading Kokoro model files (~340 MB)..."
mkdir -p "${KOKORO_MODELS_DIR}"
if [[ ! -f "${KOKORO_MODELS_DIR}/kokoro-v1.0.onnx" ]]; then
  curl -fsSL --retry 3 -o "${KOKORO_MODELS_DIR}/kokoro-v1.0.onnx" \
    "${KOKORO_RELEASE_URL}/kokoro-v1.0.onnx"
fi
if [[ ! -f "${KOKORO_MODELS_DIR}/voices-v1.0.bin" ]]; then
  curl -fsSL --retry 3 -o "${KOKORO_MODELS_DIR}/voices-v1.0.bin" \
    "${KOKORO_RELEASE_URL}/voices-v1.0.bin"
fi

log "5/7  Downloading Piper voice models..."
mkdir -p "${PIPER_VOICES_DIR}"
for voice_path in "${PIPER_VOICES[@]}"; do
  voice_name="$(basename "${voice_path}")"
  if [[ ! -f "${PIPER_VOICES_DIR}/${voice_name}.onnx" ]]; then
    curl -fsSL --retry 3 -o "${PIPER_VOICES_DIR}/${voice_name}.onnx" \
      "${PIPER_VOICES_URL}/${voice_path}.onnx"
  fi
  if [[ ! -f "${PIPER_VOICES_DIR}/${voice_name}.onnx.json" ]]; then
    curl -fsSL --retry 3 -o "${PIPER_VOICES_DIR}/${voice_name}.onnx.json" \
      "${PIPER_VOICES_URL}/${voice_path}.onnx.json"
  fi
done

log "6/7  Installing Kokoro CLI wrapper at ${KOKORO_WRAPPER}..."
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cp "${SCRIPT_DIR}/kokoro-tts.py" "${KOKORO_WRAPPER}"
chmod +x "${KOKORO_WRAPPER}"

log "7/7  Smoke test..."
TEST_PIPER="/tmp/install-test-piper.wav"
TEST_KOKORO="/tmp/install-test-kokoro.wav"
echo "Installation test." | "${VENV_PATH}/bin/piper" \
  -m "${PIPER_VOICES_DIR}/en_GB-alan-medium.onnx" -f "${TEST_PIPER}" 2>/dev/null
echo "Installation test." | "${KOKORO_WRAPPER}" af_bella "${TEST_KOKORO}" 2>/dev/null

if file "${TEST_PIPER}" | grep -q "WAVE audio" && file "${TEST_KOKORO}" | grep -q "WAVE audio"; then
  rm -f "${TEST_PIPER}" "${TEST_KOKORO}"
  log "✓ Both engines verified working."
  log ""
  log "Next steps:"
  log "  1. Copy api/tts.route.ts to your Next.js app at app/api/tts/route.ts"
  log "  2. Add the voice picker from client/voice-integration.html to your frontend"
  log "  3. Rebuild your app and restart"
  log ""
  log "Documentation: README.md, INSTALL.md, SECURITY.md, PRD.md"
else
  err "Smoke test failed. Check ${TEST_PIPER} and ${TEST_KOKORO}."
  exit 1
fi
