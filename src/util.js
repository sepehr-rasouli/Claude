// Maths, seeded randomness and noise shared by every module.
export const TAU = Math.PI * 2;
export const clamp = (v, a = 0, b = 1) => (v < a ? a : v > b ? b : v);
export const lerp = (a, b, t) => a + (b - a) * t;
export const smooth = (a, b, v) => { const t = clamp((v - a) / (b - a)); return t * t * (3 - 2 * t); };
/** Frame-rate independent smoothing factor. */
export const damp = (rate, dt) => 1 - Math.exp(-rate * dt);
export const wrapPi = a => { while (a > Math.PI) a -= TAU; while (a < -Math.PI) a += TAU; return a; };

export function RNG(seed) {
  let s = seed >>> 0;
  const f = () => {
    s = (s + 0x6d2b79f5) >>> 0;
    let t = s;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
  f.range = (a, b) => a + (b - a) * f();
  f.int = (a, b) => Math.floor(f.range(a, b + 1));
  f.pick = a => a[Math.floor(f() * a.length)];
  return f;
}

export const hash2 = (x, y, s = 0) => {
  let h = Math.imul(x | 0, 374761393) + Math.imul(y | 0, 668265263) + Math.imul(s | 0, 1274126177);
  h = Math.imul(h ^ (h >>> 13), 1274126177);
  return ((h ^ (h >>> 16)) >>> 0) / 4294967296;
};

/** Value noise in 0..1, plus fractal and ridged variants. */
export function Noise(seed) {
  const n = (x, y) => {
    const xi = Math.floor(x), yi = Math.floor(y);
    let u = x - xi, v = y - yi;
    u = u * u * (3 - 2 * u); v = v * v * (3 - 2 * v);
    return lerp(lerp(hash2(xi, yi, seed), hash2(xi + 1, yi, seed), u),
      lerp(hash2(xi, yi + 1, seed), hash2(xi + 1, yi + 1, seed), u), v);
  };
  n.fbm = (x, y, o = 4) => { let a = 0.5, s = 0, t = 0; while (o--) { s += a * n(x, y); t += a; a *= 0.5; x = x * 2.03 + 17; y = y * 2.03 - 9; } return s / t; };
  n.ridge = (x, y, o = 4) => { let a = 0.5, s = 0, t = 0; while (o--) { s += a * (1 - Math.abs(2 * n(x, y) - 1)); t += a; a *= 0.5; x = x * 2.03 + 31; y = y * 2.03 + 5; } return s / t; };
  return n;
}

export const hex = c => [(c >> 16) & 255, (c >> 8) & 255, c & 255];
export const css = c => '#' + c.toString(16).padStart(6, '0');
export const mixHex = (a, b, t) => {
  const A = hex(a), B = hex(b);
  return (Math.round(lerp(A[0], B[0], t)) << 16) | (Math.round(lerp(A[1], B[1], t)) << 8) | Math.round(lerp(A[2], B[2], t));
};
export const fmtTime = t => { t = Math.max(0, t); return Math.floor(t / 60) + ':' + String(Math.floor(t % 60)).padStart(2, '0'); };
