# API Reference

## `POST /api/tts`

Synthesize speech from text and return WAV audio.

### Request

```http
POST /api/tts
Content-Type: application/json
```

```json
{
  "text": "Good evening Arthur.",
  "voice": "kokoro-af_bella"
}
```

### Parameters

| Field | Type | Required | Default | Constraints |
|---|---|---|---|---|
| `text` | string | yes | — | 1-4000 characters, non-empty after trim |
| `voice` | string | no | `kokoro-af_bella` | Must match an entry in the `VOICES` map |

### Responses

#### 200 OK

```http
HTTP/1.1 200 OK
Content-Type: audio/wav
Content-Length: 272428
Cache-Control: no-store

<binary WAV data: 16-bit PCM, mono, 22050 Hz (Piper) or 24000 Hz (Kokoro)>
```

#### 400 Bad Request

```json
{ "error": "text required" }
```
```json
{ "error": "text too long (max 4000 chars)" }
```
```json
{ "error": "unknown voice: kokoro-foo" }
```
```json
{ "error": "invalid json" }
```

#### 500 Internal Server Error

```json
{ "error": "synthesis failed" }
```

Server-side stderr will contain the engine's exit code and first 500 chars of error output.

### Latency expectations

| Engine | Text length | Typical latency (4-core CPU, no GPU) |
|---|---|---|
| Kokoro | ~15 words | 2-3 seconds |
| Kokoro | ~100 words | 5-7 seconds |
| Piper | ~15 words | 1-2 seconds |
| Piper | ~100 words | 3-5 seconds |

Add 200-400ms for subprocess startup overhead. Add network latency if served behind a reverse proxy.

### Sample integrations

#### `curl`

```bash
curl -X POST https://your-app.com/api/tts \
  -H "Content-Type: application/json" \
  -d '{"text":"Hello world.","voice":"kokoro-af_bella"}' \
  -o output.wav
```

#### Browser (`fetch`)

```javascript
const res = await fetch('/api/tts', {
  method: 'POST',
  headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify({ text: 'Hello world.', voice: 'kokoro-af_bella' }),
});
const blob = await res.blob();
const audio = new Audio(URL.createObjectURL(blob));
await audio.play();
```

#### Node.js (server-to-server)

```javascript
import { writeFile } from 'node:fs/promises';

const res = await fetch('https://your-app.com/api/tts', {
  method: 'POST',
  headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify({ text: 'Hello world.', voice: 'kokoro-af_bella' }),
});
const buf = Buffer.from(await res.arrayBuffer());
await writeFile('output.wav', buf);
```

#### Python (server-to-server)

```python
import requests

res = requests.post(
    "https://your-app.com/api/tts",
    json={"text": "Hello world.", "voice": "kokoro-af_bella"},
)
with open("output.wav", "wb") as f:
    f.write(res.content)
```

## Voice catalog endpoint (optional extension)

Not currently implemented but recommended for v1.5:

```http
GET /api/tts/voices
```

Would return the JSON list of available voices for client-side dropdown population, eliminating the need to keep frontend lists in sync with backend `VOICES` map manually.
