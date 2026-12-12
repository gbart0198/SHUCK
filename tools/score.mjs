// Render SHUCK's original score and shoreline with `node tools/score.mjs` from the repo root.
// 32 bars of 6/8. All tails wrap into the pickup, including the two tape echoes.
import { mkdir, writeFile } from 'node:fs/promises'
await mkdir('audio', {recursive:true})
const rate = 24000, beat = 1 / 3, tau = Math.PI * 2
let seed = 7331
const noise = () => (seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0) / 2147483648 - 1
const channels = seconds => [new Float32Array(seconds * rate), new Float32Array(seconds * rate)]
const score = channels(64), sea = channels(16)

function note(at, midi, amp, pan, decay, tone = 'pluck') {
  const f = 440 * 2 ** ((midi - 69) / 12)
  const start = Math.round((at * beat + noise() * 0.007 + 64) * rate)
  for (let i = 0; i < rate * decay * 7; i++) {
    const t = i / rate, a = tau * t * f
    let v = Math.sin(a) + 0.31 * Math.sin(2.003 * a) + 0.16 * Math.sin(a * 3.001) * Math.exp(-t * 12)
    if (tone === 'glass') v = Math.sin(a) + 0.26 * Math.sin(a * 3.97) * Math.exp(-t * 9)
    if (tone === 'reed') v = Math.sin(a + 0.23 * Math.sin(t * 31)) + 0.18 * Math.sin(a * 2.007) + 0.025 * noise()
    const sample = v * amp * Math.exp(-t / decay) * Math.min(1, t * (tone === 'reed' ? 11 : 250))
    const index = (start + i) % score[0].length
    score[0][index] += sample * (1 - pan)
    score[1][index] += sample * (1 + pan)
  }
}

const chords = [
  [38, 57, 62, 66, 69], [33, 57, 61, 64, 71], [35, 54, 59, 62, 69], [30, 54, 57, 61, 64],
  [31, 55, 59, 62, 69], [38, 54, 57, 62, 66], [28, 55, 59, 62, 66], [33, 57, 62, 64, 69],
]
const refrain = [
  [74, 0, 78, 81, 0, 78], [76, 0, 0, 73, 0, 69], [71, 74, 0, 78, 0, 0], [0, 0, 0, 0, 69, 73],
  [74, 0, 71, 69, 0, 67], [66, 0, 0, 69, 0, 0], [67, 0, 71, 74, 0, 76], [73, 0, 0, 0, 0, 0],
]
for (let bar = 0; bar < 32; bar++) {
  const b = bar * 6, verse = Math.floor(bar / 8)
  const c = chords[(bar + (verse === 2 ? 4 : 0)) % 8]
  note(b, c[0], 0.44, 0, 0.51)
  note(b + 3, c[0] + 12, 0.17, 0.08, 0.28)
  for (const [i, n] of [1, 2, 3, 4, 3, 2].entries()) {
    if (verse === 2 && i % 2 || bar % 4 === 3 && i > 3) continue
    note(b + i + 0.025, c[n], 0.15 + noise() * 0.028, -0.34, 0.29)
  }
  if (verse === 0 || verse === 3) {
    for (const [i, m] of refrain[bar % 8].entries()) {
      if (m) note(b + i, m, 0.21, 0.20, verse === 0 ? 0.28 : 0.35, verse === 0 ? 'glass' : 'reed')
    }
  } else {
    for (const i of [0, 3, 5]) if (noise() > -0.45)
      note(b + i, c[1 + Math.floor((noise() + 1) * 2)] + 12, 0.13, 0.32, 0.37, 'glass')
  }
  if (verse !== 2) for (const i of [2, 3, 5]) {
    const start = (b + i) * 8000
    for (let j = 0; j < 2200; j++) {
      const v = noise() * Math.exp(-j / 410) * (i === 3 ? 0.062 : 0.022)
      score[0][start + j] += v
      score[1][start + j] += v * 0.68
    }
  }
}
for (const [i, channel] of score.map(c => c.slice()).entries()) {
  for (let j = 0; j < channel.length; j++) {
    score[1-i][(j + 12120) % channel.length] += channel[j] * 0.16
    score[i][(j + 20240) % channel.length] += channel[j] * 0.08
  }
}
for (const [i, channel] of sea.entries()) {
  let low = 0, mid = 0
  for (let j = 0; j < channel.length; j++) {
    const x = tau * (j / channel.length), swell = (0.5 + 0.5 * Math.sin(3 * x + 0.32 * i + Math.sin(2 * x))) ** 2
    const n = noise()
    low += (n - low) * 0.045
    mid += (n - mid) * 0.39
    channel[j] = (low * (0.56 + swell) + mid * 0.16 * swell + n * 0.028) * Math.min(1, j / 300, (channel.length - j - 1) / 300)
  }
}

async function wav(name, data) {
  const bytes = new Uint8Array(44 + data[0].length * 4), dv = new DataView(bytes.buffer)
  const tag = (pos, str) => [...str].forEach((c, i) => bytes[pos + i] = c.charCodeAt(0))
  const word = (pos, n) => dv.setInt16(pos, n, true), long = (pos, n) => dv.setUint32(pos, n, true)
  tag(0, 'RIFF'); long(4, bytes.length - 8); tag(8, 'WAVEfmt '); long(16, 16)
  word(20, 1); word(22, 2); long(24, rate); long(28, rate * 4); word(32, 4); word(34, 16)
  tag(36, 'data'); long(40, bytes.length - 44)
  for (const [i, channel] of data.entries()) for (let j = 0; j < channel.length; j++)
    word(44 + j * 4 + i * 2, Math.round(Math.tanh(channel[j]) * 30000))
  await writeFile('audio/' + name + '.wav', bytes)
}
await wav('borrowed_tide', score)
await wav('breakers', sea)
