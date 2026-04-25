import { NextRequest, NextResponse } from 'next/server'
import { spawn } from 'node:child_process'
import { promises as fs } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { randomUUID } from 'node:crypto'

export const runtime = 'nodejs'
export const maxDuration = 60

const PIPER_BIN = '/opt/piper-venv/bin/piper'
const KOKORO_SCRIPT = '/opt/kokoro-tts.py'

// Voice key → engine + model/voice descriptor
type VoiceConfig = { engine: 'piper'; model: string } | { engine: 'kokoro'; voice: string }

const VOICES: Record<string, VoiceConfig> = {
  // Kokoro voices (higher quality, default-tier)
  'kokoro-af_bella':    { engine: 'kokoro', voice: 'af_bella' },
  'kokoro-af_heart':    { engine: 'kokoro', voice: 'af_heart' },
  'kokoro-af_nova':     { engine: 'kokoro', voice: 'af_nova' },
  'kokoro-af_sky':      { engine: 'kokoro', voice: 'af_sky' },
  'kokoro-bf_emma':     { engine: 'kokoro', voice: 'bf_emma' },
  'kokoro-bf_isabella': { engine: 'kokoro', voice: 'bf_isabella' },
  'kokoro-am_michael':  { engine: 'kokoro', voice: 'am_michael' },
  'kokoro-bm_george':   { engine: 'kokoro', voice: 'bm_george' },
  // Piper voices (legacy, lower quality but very fast)
  'piper-alan': { engine: 'piper', model: '/opt/piper-voices/en_GB-alan-medium.onnx' },
  'piper-ryan': { engine: 'piper', model: '/opt/piper-voices/en_US-ryan-high.onnx' },
}

const MAX_TEXT_LENGTH = 4000

export async function POST(req: NextRequest) {
  let body: { text?: string; voice?: string }
  try {
    body = await req.json()
  } catch {
    return NextResponse.json({ error: 'invalid json' }, { status: 400 })
  }

  const text = (body.text || '').trim()
  const voiceKey = body.voice || 'kokoro-af_bella'

  if (!text) return NextResponse.json({ error: 'text required' }, { status: 400 })
  if (text.length > MAX_TEXT_LENGTH) {
    return NextResponse.json({ error: `text too long (max ${MAX_TEXT_LENGTH} chars)` }, { status: 400 })
  }

  const cfg = VOICES[voiceKey]
  if (!cfg) {
    return NextResponse.json({ error: `unknown voice: ${voiceKey}` }, { status: 400 })
  }

  const tmpFile = join(tmpdir(), `tts-${randomUUID()}.wav`)
  try {
    const ok = cfg.engine === 'piper'
      ? await runPiper(text, cfg.model, tmpFile)
      : await runKokoro(text, cfg.voice, tmpFile)
    if (!ok) {
      return NextResponse.json({ error: 'synthesis failed' }, { status: 500 })
    }
    const wav = await fs.readFile(tmpFile)
    return new NextResponse(new Uint8Array(wav), {
      status: 200,
      headers: {
        'Content-Type': 'audio/wav',
        'Cache-Control': 'no-store',
        'Content-Length': String(wav.length),
      },
    })
  } finally {
    fs.unlink(tmpFile).catch(() => {})
  }
}

function runProc(cmd: string, args: string[], stdin: string, timeoutMs: number): Promise<boolean> {
  return new Promise((resolve) => {
    const proc = spawn(cmd, args, { stdio: ['pipe', 'pipe', 'pipe'] })
    let stderr = ''
    let settled = false
    const finish = (ok: boolean) => {
      if (settled) return
      settled = true
      resolve(ok)
    }
    proc.stderr.on('data', (chunk: Buffer) => { stderr += chunk.toString() })
    proc.on('error', (err) => {
      console.error(`[tts] spawn error (${cmd}):`, err)
      finish(false)
    })
    proc.on('close', (code) => {
      if (code !== 0) {
        console.error(`[tts] ${cmd} exit ${code}:`, stderr.slice(0, 500))
        finish(false)
        return
      }
      finish(true)
    })
    proc.stdin.write(stdin)
    proc.stdin.end()
    setTimeout(() => {
      if (!settled) {
        proc.kill('SIGKILL')
        finish(false)
      }
    }, timeoutMs)
  })
}

function runPiper(text: string, model: string, outFile: string): Promise<boolean> {
  return runProc(PIPER_BIN, ['-m', model, '-f', outFile], text, 50000)
}

function runKokoro(text: string, voice: string, outFile: string): Promise<boolean> {
  return runProc(KOKORO_SCRIPT, [voice, outFile], text, 50000)
}
