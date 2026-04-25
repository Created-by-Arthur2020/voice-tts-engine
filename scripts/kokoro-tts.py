#!/opt/piper-venv/bin/python
"""
Kokoro TTS CLI wrapper.
Usage: kokoro-tts.py <voice> <output_wav>
Reads text from stdin, writes WAV to output_wav.
"""
import sys
import soundfile as sf
from kokoro_onnx import Kokoro

MODEL = "/opt/kokoro-models/kokoro-v1.0.onnx"
VOICES = "/opt/kokoro-models/voices-v1.0.bin"

def main():
    if len(sys.argv) != 3:
        print("usage: kokoro-tts.py <voice> <output.wav>", file=sys.stderr)
        sys.exit(2)
    voice, out_path = sys.argv[1], sys.argv[2]
    text = sys.stdin.read().strip()
    if not text:
        print("empty text", file=sys.stderr)
        sys.exit(2)
    k = Kokoro(MODEL, VOICES)
    samples, sr = k.create(text, voice=voice, speed=1.0, lang="en-us")
    sf.write(out_path, samples, sr)

if __name__ == "__main__":
    main()
