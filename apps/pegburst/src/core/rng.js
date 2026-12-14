export const utcSeed = (now = Date.now()) => new Date(now).toISOString().slice(0,10)
export function hash(value) {
  let n = 2166136261
  for (const char of String(value)) n = Math.imul(n ^ char.codePointAt(0),16777619)
  return n >>> 0
}
export function random(seed) {
  let n = hash(seed)
  return () => {
    n = (n + 0x6d2b79f5) | 0
    let t = Math.imul(n ^ n >>> 15, n | 1)
    t ^= t + Math.imul(t ^ t >>> 7,t | 61)
    return ((t ^ t >>> 14) >>> 0) / 4294967296
  }
}
