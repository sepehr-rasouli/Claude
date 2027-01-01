// World generation: height field, flight course, canyon carving, baked light,
// chunked terrain mesh, scenery instancing and exact box collision.
import * as THREE from 'three';
import { RNG, Noise, clamp, lerp, smooth, hex, TAU, wrapPi } from './util.js';
import { boxGeo, modelMat, terrainMat, seaMat, setMood, HIDE } from './gfx.js';
import { PROPS } from './models.js';

export const R = 960, CELL = 6, N = (R * 2) / CELL, DS = 10;
const CH = 40, V31 = 31 * 31 / 14;
const cellOf = v => Math.floor((v + R) / CELL);
const UP = new THREE.Vector3(0, 1, 0);

const geoCache = {}, colCache = {};
export const propGeo = id => (geoCache[id] ||= boxGeo(PROPS[id]));
/** Collision boxes in model space, with inverse rotation where a part is turned. */
function colliders(id) {
  return (colCache[id] ||= PROPS[id].map(([x, y, z, w, h, d, , , rot]) => ({
    x, y: y + h / 2, z, hx: w / 2, hy: h / 2, hz: d / 2, r: Math.hypot(w, h, d) / 2,
    inv: rot ? new THREE.Matrix4().makeRotationFromEuler(new THREE.Euler(...rot)).invert() : null,
  })));
}

/** The course: a smooth 3D line sampled every DS metres, with ideal bank for each point. */
export class Course {
  constructor(xz, closed) { this.xz = xz; this.closed = closed; this.n = xz.length; this.len = (this.n - (closed ? 0 : 1)) * DS; this.y = new Float32Array(this.n); }
  wrap(i) { return this.closed ? ((i % this.n) + this.n) % this.n : clamp(i, 0, this.n - 1); }
  finish() {
    this.T = []; this.bank = new Float32Array(this.n);
    for (let i = 0; i < this.n; i++) { const a = this.wrap(i - 1), b = this.wrap(i + 1); this.T.push(new THREE.Vector3(this.xz[b][0] - this.xz[a][0], this.y[b] - this.y[a], this.xz[b][1] - this.xz[a][1]).normalize()); }
    const raw = this.T.map((t, i) => { const a = this.T[this.wrap(i - 2)], b = this.T[this.wrap(i + 2)]; return -wrapPi(Math.atan2(b.x, b.z) - Math.atan2(a.x, a.z)) / (4 * DS); });
    for (let i = 0; i < this.n; i++) { let s = 0; for (let k = -2; k <= 2; k++) s += raw[this.wrap(i + k)]; this.bank[i] = clamp(Math.atan(V31 * s / 5), -1.08, 1.08); }
  }
  at(s, o = new THREE.Vector3()) { const f = s / DS, i = Math.floor(f), t = f - i, a = this.wrap(i), b = this.wrap(i + 1); return o.set(lerp(this.xz[a][0], this.xz[b][0], t), lerp(this.y[a], this.y[b], t), lerp(this.xz[a][1], this.xz[b][1], t)); }
  tan(s, o = new THREE.Vector3()) { return o.copy(this.T[this.wrap(Math.round(s / DS))]); }
  bankAt(s) { return this.bank[this.wrap(Math.round(s / DS))]; }
  /** Point offset sideways (right +) and upwards from the course. */
  off(s, side, up, o = new THREE.Vector3()) { const t = this.tan(s), l = Math.hypot(t.x, t.z) || 1; this.at(s, o); o.x += -t.z / l * side; o.z += t.x / l * side; o.y += up; return o; }
  /** Local search for the closest arc-length to p near s. */
  near(p, s, span = 90) {
    let best = s, bd = 1e9;
    for (let q = s - span; q <= s + span; q += DS / 2) { if (!this.closed && (q < 0 || q > this.len)) continue; const a = this.at(q, tv), d = (a.x - p.x) ** 2 + (a.z - p.z) ** 2 + (a.y - p.y) ** 2 * 0.4; if (d < bd) { bd = d; best = q; } }
    return { s: best, d: Math.sqrt(bd) };
  }
}
const tv = new THREE.Vector3();

function openCourse(rnd, len, curvy, hAt) {
  let best = null, bs = 1e9;
  for (let k = 0; k < 26; k++) {
    const a0 = rnd() * TAU, r0 = rnd.range(420, 640); let x = Math.cos(a0) * r0, z = Math.sin(a0) * r0;
    let psi = Math.atan2(-x, -z) + rnd.pick([-1, 1]) * rnd.range(0.7, 1.5), kap = 0, kt = 0, left = 8, flip = rnd.pick([-1, 1]), chic = 0;
    const p = [];
    for (let i = 0; i <= len / DS; i++) {
      p.push([x, z]);
      if (left-- <= 0) {
        if (chic > 0) { chic--; flip = -flip; const r = lerp(120, 78, curvy); kt = flip / r; left = Math.round(r * rnd.range(0.9, 1.3) / DS); }
        else if (rnd() < 0.36) { kt = 0; left = rnd.int(7, 14); }
        else if (rnd() < 0.3 + curvy * 0.2) { chic = rnd.int(2, 4); left = 0; }
        else { flip = rnd() < 0.65 ? -flip : flip; const r = rnd.range(lerp(125, 72, curvy), lerp(210, 130, curvy)); kt = flip / r; left = Math.round(r * rnd.range(0.8, lerp(1.6, 2.6, curvy)) / DS); }
      }
      let k2 = kt; const rr = Math.hypot(x, z);
      if (rr > 560) { const e = wrapPi(Math.atan2(-x, -z) - psi); if (Math.abs(e) > 1.1) { k2 = Math.sign(e) / lerp(150, 80, clamp((rr - 560) / 140)); left = Math.max(left, 2); } }
      kap += (k2 - kap) * 0.38; psi += kap * DS; x += Math.sin(psi) * DS; z += Math.cos(psi) * DS;
    }
    let s = 0, out = 0;
    for (let i = 0; i < p.length; i += 3) {
      out = Math.max(out, Math.hypot(...p[i])); s += hAt(p[i][0], p[i][1]) * 0.05;
      for (let j = i + 18; j < p.length; j += 3) { const d = Math.hypot(p[i][0] - p[j][0], p[i][1] - p[j][1]); if (d < 90) s += (90 - d) * 0.06; }
    }
    s += Math.max(0, out - 740) * 5; if (s < bs) { bs = s; best = p; }
  }
  return new Course(best, false);
}
function loopCourse(rnd, curvy, target = 3000) {
  const ph = [2, 3, 5, 7, 9].map((k, i) => [k, rnd() * TAU, rnd.range(0.7, 1) * [90, 60, 34, 21, 7][i] * lerp(0.6, 1.1, curvy)]);
  const raw = []; let L = 0;
  for (let i = 0; i <= 1440; i++) { const a = i / 1440 * TAU; let r = target / 6.9; for (const [k, p, m] of ph) r += m * Math.cos(k * a + p); raw.push([Math.cos(a) * r, Math.sin(a) * r]); if (i) L += Math.hypot(raw[i][0] - raw[i - 1][0], raw[i][1] - raw[i - 1][1]); }
  const n = Math.round(L / DS), st = L / n, out = []; let acc = 0, nx = 0;
  for (let i = 1; i < raw.length && out.length < n; i++) { const d = Math.hypot(raw[i][0] - raw[i - 1][0], raw[i][1] - raw[i - 1][1]); while (acc + d >= nx && out.length < n) { const t = (nx - acc) / d; out.push([lerp(raw[i - 1][0], raw[i][0], t), lerp(raw[i - 1][1], raw[i][1], t)]); nx += st; } acc += d; }
  return new Course(out, true);
}

export class World {
  constructor(L, opt) {
    this.L = L; this.opt = opt; this.group = new THREE.Group(); setMood(L);
    const rnd = this.rnd = RNG(opt.seed), no = Noise(opt.seed * 7 + 3); this.dispose_ = [];
    // --- raw heights
    const raw = this.raw = new Float32Array(N * N);
    for (let j = 0; j < N; j++) for (let i = 0; i < N; i++) { const x = (i + 0.5) * CELL - R, z = (j + 0.5) * CELL - R, r = Math.hypot(x, z); raw[j * N + i] = r > 940 ? -14 : lerp(-14, L.h(x, z, no), smooth(930, 770, r)); }
    const rawAt = (x, z) => raw[clamp(cellOf(z), 0, N - 1) * N + clamp(cellOf(x), 0, N - 1)];
    const C = this.course = opt.closed ? loopCourse(rnd, opt.curvy, opt.loop) : openCourse(rnd, opt.len, opt.curvy, rawAt);
    // --- distance to course, then canyon carving
    const W = L.carve ? Math.ceil(L.carve.w * 3.4 / CELL) : 5, dist = this.dist = new Float32Array(N * N).fill(1e4), near = new Int32Array(N * N);
    C.xz.forEach(([x, z], k) => { const ci = cellOf(x), cj = cellOf(z); for (let j = Math.max(0, cj - W); j <= Math.min(N - 1, cj + W); j++) for (let i = Math.max(0, ci - W); i <= Math.min(N - 1, ci + W); i++) { const d = Math.hypot((i + 0.5) * CELL - R - x, (j + 0.5) * CELL - R - z) * (L.carve && !C.closed && k > C.n - 9 ? 0.6 : 1), q = j * N + i; if (d < dist[q]) { dist[q] = d; near[q] = k; } } });
    if (L.carve) {
      const { w, floor, wall } = L.carve, fl = C.xz.map(([x, z]) => Math.max(4, rawAt(x, z))), fb = fl.map((_, i) => { let s = 0; for (let k = -14; k <= 14; k++) s += fl[C.wrap(i + k)]; return 6 + s / 29 * floor; });
      for (let q = 0; q < N * N; q++) { const d = dist[q]; if (d > 999) continue; const last = !C.closed && near[q] > C.n - 16; let h = (last ? Math.min(raw[q], fb[near[q]] + 16) : raw[q]) + (last ? 0 : wall) * smooth(w * 0.9, w * 1.6, d) * smooth(w * 3.4, w * 1.8, d) * smooth(-6, 6, raw[q] + 6); raw[q] = lerp(fb[near[q]] + 3 * no(q % N * 0.2, (q / N | 0) * 0.2), h, smooth(w * 0.72, w * 1.25, d)); }
    }
    // --- quantise into voxel columns
    const H = this.H = new Float32Array(N * N), st = L.step;
    for (let q = 0; q < N * N; q++) H[q] = raw[q] < 0.8 ? 0 : Math.max(1, Math.round(raw[q] / st)) * st;
    // --- course altitude: envelope of terrain with a slope limit, then smoothing
    const lo = opt.low ?? 13, y = C.y, base = new Float32Array(C.n), rr = L.carve ? 2 : 3, sl = 0.25 * DS;
    for (let k = 0; k < C.n; k++) { const ci = cellOf(C.xz[k][0]), cj = cellOf(C.xz[k][1]); let m = 0; for (let j = -rr; j <= rr; j++) for (let i = -rr; i <= rr; i++) m = Math.max(m, H[clamp(cj + j, 0, N - 1) * N + clamp(ci + i, 0, N - 1)]); base[k] = y[k] = m + lo + 5 + 5 * Math.sin(k * 0.16 + opt.seed); }
    for (let p = 0; p < 2; p++) { for (let k = 1; k < C.n * (C.closed ? 2 : 1); k++) { const a = C.wrap(k), b = C.wrap(k - 1); y[a] = Math.max(y[a], y[b] - sl); } for (let k = C.n * (C.closed ? 2 : 1) - 2; k >= 0; k--) { const a = C.wrap(k), b = C.wrap(k + 1); y[a] = Math.max(y[a], y[b] - sl); } }
    for (let p = 0; p < 5; p++) { const c = y.slice(); for (let k = 0; k < C.n; k++) y[k] = Math.max(base[k] - 7, (c[C.wrap(k - 2)] + c[C.wrap(k - 1)] + c[k] + c[C.wrap(k + 1)] + c[C.wrap(k + 2)]) / 5); }
    C.finish();
    this.placeProps(rnd, no); this.bake(no); this.makeSea(); this.makeClouds(rnd);
  }
  h(x, z) { const i = cellOf(x), j = cellOf(z); return i < 0 || j < 0 || i >= N || j >= N ? 0 : this.H[j * N + i]; }
  /** Highest column under a small footprint. */
  ground(x, z) { return Math.max(this.h(x, z), this.h(x + 0.8, z), this.h(x - 0.8, z), this.h(x, z + 0.8), this.h(x, z - 0.8)); }
  isSea(x, z) { return this.h(x, z) <= 0; }
  wind(p, o) { const L = this.L, t = this.t || 0, g = L.gust * (Math.sin(t * 0.7 + p.x * 0.01) + Math.sin(t * 1.9 + p.z * 0.013)); o.set(L.wind[0] * 0.4 + g, Math.sin(t * 1.3 + p.x * 0.02) * L.gust * 0.6 + this.slope(p), L.wind[2] * 0.4 + g * 0.6); if (this.tail) o.add(this.tail); return o; }
  /** Slope lift: wind that meets a hillside has to go up it, and sinks a little behind the crest. */
  slope(p) {
    const L = this.L; let wx = L.wind[0], wz = L.wind[2]; const l = Math.hypot(wx, wz); if (l < 0.5) return 0; wx /= l; wz /= l; const g = this.h(p.x, p.z), alt = p.y - g; if (alt > 60 || alt < -4) return 0;
    const s = clamp((this.h(p.x + wx * 14, p.z + wz * 14) - this.h(p.x - wx * 14, p.z - wz * 14)) / 28, -0.6, 1.1); if (Math.abs(s) < 0.12) return 0; const k = s * (4.4 + l * 0.8) * Math.exp(-Math.max(0, alt - 8) / 28); return clamp(k, -1.2, 6);
  }

  addProp(id, x, y, z, yaw, s, nc) {
    const g = propGeo(id), o = { id, x, y, z, yaw, s, nc, c: Math.cos(yaw), n: Math.sin(yaw), r: g.boundingSphere.radius * s, cy: y + g.boundingSphere.center.y * s, m: new THREE.Matrix4().compose(tv.set(x, y, z), new THREE.Quaternion().setFromAxisAngle(UP, yaw), new THREE.Vector3(s, s, s)) };
    (this.types[id] ||= []).push(o);
    if (!nc) { const rr = o.r + 6; for (let i = Math.floor((x - rr) / 48); i <= Math.floor((x + rr) / 48); i++) for (let j = Math.floor((z - rr) / 48); j <= Math.floor((z + rr) / 48); j++) { const k = i * 1000 + j; (this.hash.get(k) || this.hash.set(k, []).get(k)).push(o); } }
    return o;
  }
  placeProps(rnd, no) {
    this.types = {}; this.hash = new Map(); const L = this.L, C = this.course, H = this.H, tot = L.props.reduce((a, p) => a + p[1], 0), count = L.id === 'neon' ? 1500 : 2100, occ = new Uint8Array(N * N);
    for (let k = 0; k < count; k++) {
      let u = rnd() * tot, P = L.props[0]; for (const p of L.props) { if ((u -= p[1]) <= 0) { P = p; break; } }
      const [id, , mn, mx, nc] = P; let x, z;
      if (rnd() < 0.62) { const p = C.off(rnd() * C.len, rnd.pick([-1, 1]) * rnd.range(nc ? 0 : 16, 120), 0, tv); x = p.x; z = p.z; } else { x = rnd.range(-860, 860); z = rnd.range(-860, 860); }
      const i = cellOf(x), j = cellOf(z); if (i < 3 || j < 3 || i > N - 4 || j > N - 4) continue;
      const q = j * N + i, h = H[q], g = propGeo(id), rad = Math.min(30, g.boundingSphere.radius);
      if (id === 'ship') { if (this.raw[q] > -7) continue; } else {
        if (h < mn || h > mx || h <= 0 || occ[q]) continue;
        const e = rad > 9 ? 2 : 1, dh = Math.max(Math.abs(H[q + e] - h), Math.abs(H[q - e] - h), Math.abs(H[q + e * N] - h), Math.abs(H[q - e * N] - h)); if (dh > L.step * (rad > 9 ? 1.2 : 1.6)) continue;
      }
      if (L.id === 'neon' && !nc && id !== 'lamp') { x = (Math.floor(x / 48) + 0.5) * 48 + 3; z = (Math.floor(z / 48) + 0.5) * 48 + 3; const q2 = cellOf(z) * N + cellOf(x); if (occ[q2] || H[q2] < 4) continue; occ[q2] = 1; }
      const s = L.id === 'neon' ? rnd.range(0.9, 1.2) : rnd.range(0.8, 1.3); g.computeBoundingBox();
      if (!nc) {
        const bb = g.boundingBox, foot = Math.max(bb.max.x, bb.max.z) * s * 1.2; let bad = false;
        for (let m = 0; m < C.n; m++) { const d = Math.hypot(C.xz[m][0] - x, C.xz[m][1] - z); if (d < foot + (!C.closed && m > C.n - 6 ? 34 : m < 9 ? 24 : L.id === 'neon' ? 18 : 15) && h + bb.max.y * s > C.y[m] - 9) { bad = true; break; } } if (bad) continue;
        const cr = Math.ceil(foot / CELL * 0.5); for (let a = -cr; a <= cr; a++) for (let b = -cr; b <= cr; b++) occ[clamp(q + a * N + b, 0, N * N - 1)] = 1;
      }
      this.addProp(id, x, h, z, L.id === 'neon' ? 0 : rnd.int(0, 3) * Math.PI / 2 + (rad > 9 ? 0 : rnd.range(-0.4, 0.4)), s, nc);
    }
    // arches to fly through, on straight parts of the course
    this.arches = [];
    if (L.arch && !this.opt.noArch) for (let s = 230; s < C.len - 140; s += 20) if (Math.abs(C.bankAt(s)) < 0.22 && Math.abs(C.bankAt(s - 40)) < 0.4 && s - (this.arches.at(-1) ?? 0) > 330) { const p = C.at(s, new THREE.Vector3()), t = C.tan(s); this.addProp(L.arch, p.x, p.y - 3, p.z, Math.atan2(t.x, t.z), 1); this.arches.push(s); }
    for (const [f, a, b, up, n, sc] of [[L.float, 24, 70, 22, C.len / 130, 1], [L.float2, 130, 260, 90, 5, 3]]) if (f) for (let k = 0; k < n; k++) { const p = C.off(rnd() * C.len, rnd.pick([-1, 1]) * rnd.range(a, b), rnd.range(-6, up), new THREE.Vector3()), i = cellOf(p.x), j = cellOf(p.z); if (i < 0 || j < 0 || i >= N || j >= N) continue; const rr = propGeo(f).boundingSphere.radius * sc; p.y = Math.max(p.y, this.h(p.x, p.z) + rr + 3); let bad = false; for (let m = 0; m < C.n; m++) if (Math.hypot(C.xz[m][0] - p.x, C.xz[m][1] - p.z) < rr + 9) bad = true; if (!bad) this.addProp(f, p.x, p.y, p.z, rnd() * TAU, sc); }
    this.pm = modelMat({ px: 1.1, near: 1 }); this.mats = {}; const TALL = { oak: 0.018, maple: 0.018, sakura: 0.02, sakuraW: 0.02, palm: 0.035, bamboo: 0.045, pine: 0.018, pineG: 0.018, acacia: 0.02, fernT: 0.035, windpine: 0.045, spooktree: 0.016, kapok: 0.01, kelp: 0.075, banner: 0.03, balloonR: 0.05, deadtree: 0.012 }, LOW = { tuft: 0.16, flower: 0.16, flowerY: 0.16, fern: 0.14, grassY: 0.18, anemone: 0.2 };
    const matFor = id => TALL[id] ? (this.mats[id] ||= modelMat({ px: 1.1, near: 1, sway: TALL[id] * (1 + L.gust * 0.25) })) : LOW[id] ? (this.mats[id] ||= modelMat({ px: 1.1, sway: LOW[id], root: 0 })) : id === 'mill' ? (this.mats.mill ||= modelMat({ px: 1.1, near: 1, spin: [4.7, 15.5] })) : this.pm; this.inst = {};
    for (const id in this.types) { const cap = Math.min(this.types[id].length, 420), m = new THREE.InstancedMesh(propGeo(id), matFor(id), cap); m.frustumCulled = false; m.count = 0; this.inst[id] = m; this.group.add(m); }
  }

  bake() {
    const L = this.L, H = this.H, sun = new THREE.Vector3(...L.sun).normalize(), sc = hex(L.sunC).map(v => v / 255 * (L.sunI ?? 0.75)), am = hex(L.amb).map(v => v / 255), gn = hex(L.gnd).map(v => v / 255);
    const sh = new Float32Array(N * N).fill(1), hl = Math.hypot(sun.x, sun.z), dx = sun.x / hl, dz = sun.z / hl, tan = sun.y / hl;
    for (let j = 0; j < N; j++) for (let i = 0; i < N; i++) { const h = H[j * N + i]; for (let k = 1; k < 13; k++) { const a = Math.round(i + dx * k), b = Math.round(j + dz * k); if (a < 0 || b < 0 || a >= N || b >= N) break; if (H[b * N + a] > h + k * CELL * tan + 1) { sh[j * N + i] = 0.12; break; } } }
    for (const id in this.types) for (const o of this.types[id]) { if (o.nc) continue; const bb = propGeo(id).boundingBox || (propGeo(id).computeBoundingBox(), propGeo(id).boundingBox), ht = Math.min(40, bb.max.y * o.s + Math.max(0, o.y - this.h(o.x, o.z))), w = Math.max(0, Math.round(Math.min(bb.max.x, bb.max.z) * o.s / CELL) - 0), n = Math.min(8, Math.ceil(ht / tan / CELL)); for (let k = 0; k <= n; k++) { const a = cellOf(o.x) - Math.round(dx * k), b = cellOf(o.z) - Math.round(dz * k); for (let u = -w; u <= w; u++) for (let v = -w; v <= w; v++) if (a + u >= 0 && b + v >= 0 && a + u < N && b + v < N) sh[(b + v) * N + a + u] = Math.min(sh[(b + v) * N + a + u], 0.35); } }
    const light = (n, s) => { const d = Math.max(0, n[0] * sun.x + n[1] * sun.y + n[2] * sun.z) * s, t = n[1] * 0.5 + 0.5; return [0, 1, 2].map(k => lerp(gn[k], am[k], t) + sc[k] * d); };
    const mat = this.tm = terrainMat(L.strata ?? 0.1), no = Noise(this.opt.seed + 99), rnd = RNG(5), DIRS = [[1, 0], [-1, 0], [0, 1], [0, -1]];
    const lt = [0.12, 0.35, 1].map(s => [s, light([0, 1, 0], s)]), topL = s => lt.find(q => q[0] >= s - 0.01)[1], sideL = DIRS.map(d => [light([d[0], 0, d[1]], 1), light([d[0], 0, d[1]], 0.2)]);
    const side = hex(L.side), get = (i, j) => (i < 0 || j < 0 || i >= N || j >= N ? 0 : H[j * N + i]);
    const tcol = new Uint8Array(N * N * 3), b8 = v => Math.min(255, v) | 0;
    for (let j = 0; j < N; j++) for (let i = 0; i < N; i++) { const q = j * N + i, h = H[q]; if (h <= 0) continue; const s = Math.max(Math.abs(get(i + 1, j) - h), Math.abs(get(i - 1, j) - h), Math.abs(get(i, j + 1) - h), Math.abs(get(i, j - 1) - h)), c = hex(L.ground(h, s, no(i * 0.09, j * 0.09), rnd(), (i + 0.5) * CELL - R, (j + 0.5) * CELL - R)); tcol[q * 3] = c[0]; tcol[q * 3 + 1] = c[1]; tcol[q * 3 + 2] = c[2]; }
    for (let cj = 0; cj < N; cj += CH) for (let ci = 0; ci < N; ci += CH) {
      const P = [], K = [], T = [], D = [], I = []; let v = 0;
      const quad = flip => { flip ? I.push(v + 1, v + 2, v + 3, v + 1, v + 3, v) : I.push(v, v + 1, v + 2, v, v + 2, v + 3); v += 4; };
      for (let j = cj; j < cj + CH; j++) for (let i = ci; i < ci + CH; i++) {
        const q = j * N + i, h = H[q]; if (h <= 0) continue;
        const x0 = i * CELL - R, z0 = j * CELL - R, x1 = x0 + CELL, z1 = z0 + CELL, c0 = tcol[q * 3], c1 = tcol[q * 3 + 1], c2 = tcol[q * 3 + 2], l = topL(sh[q]);
        const r = b8(c0 * l[0]), g = b8(c1 * l[1]), b = b8(c2 * l[2]); const ao = [];
        for (const [a, e] of [[-1, -1], [-1, 1], [1, 1], [1, -1]]) { const n = (get(i + a, j) > h) + (get(i, j + e) > h) + (get(i + a, j + e) > h); ao.push(255 * (1 - n * 0.13)); }
        P.push(x0, h, z0, x0, h, z1, x1, h, z1, x1, h, z0); for (let k = 0; k < 4; k++) { K.push(r, g, b, ao[k]); T.push(r, g, b, 255); D.push(-1); } quad(ao[0] + ao[2] < ao[1] + ao[3]);
        DIRS.forEach(([a, e], di) => {
          const nh = get(i + a, j + e); if (nh >= h) return; const y0 = nh <= 0 ? -3 : nh, sl = sideL[di][sh[q] < 0.3 ? 1 : 0];
          const f = Math.min(1, 0.86 + (rnd() * 0.2)), r = b8(side[0] * sl[0] * f), g = b8(side[1] * sl[1] * f), b = b8(side[2] * sl[2] * f), tr = b8(c0 * sl[0]), tg = b8(c1 * sl[1]), tb = b8(c2 * sl[2]);
          if (a === 1) P.push(x1, h, z1, x1, y0, z1, x1, y0, z0, x1, h, z0); else if (a === -1) P.push(x0, h, z0, x0, y0, z0, x0, y0, z1, x0, h, z1); else if (e === 1) P.push(x0, h, z1, x0, y0, z1, x1, y0, z1, x1, h, z1); else P.push(x1, h, z0, x1, y0, z0, x0, y0, z0, x0, h, z0);
          for (let k = 0; k < 4; k++) { const bot = k === 1 || k === 2; K.push(r, g, b, bot ? 190 : 255); T.push(tr, tg, tb, 255); D.push(bot ? h - y0 : 0); } quad(false);
        });
      }
      if (!v) continue; const G = new THREE.BufferGeometry();
      G.setAttribute('position', new THREE.BufferAttribute(new Float32Array(P), 3)); G.setAttribute('aCol', new THREE.BufferAttribute(new Uint8Array(K), 4, true)); G.setAttribute('aTop', new THREE.BufferAttribute(new Uint8Array(T), 4, true)); G.setAttribute('aD', new THREE.BufferAttribute(new Float32Array(D), 1)); G.setIndex(v > 65535 ? I : new THREE.BufferAttribute(new Uint16Array(I), 1));
      const m = new THREE.Mesh(G, mat); m.matrixAutoUpdate = false; this.group.add(m); this.dispose_.push(G);
    }
  }
  makeSea() {
    const d = new Uint8Array(N * N * 4); for (let q = 0; q < N * N; q++) d[q * 4] = 255 * clamp((this.raw[q] + 12) / 13); const t = new THREE.DataTexture(d, N, N); t.magFilter = t.minFilter = THREE.LinearFilter; t.needsUpdate = true;
    const m = seaMat(t, R * 2), L = this.L; ['uA', 'uB', 'uC'].forEach((k, i) => { const c = hex(L.sea[i]); m.uniforms[k].value.set(c[0] / 255, c[1] / 255, c[2] / 255); }); m.uniforms.uGlow.value = L.glow || 0; m.uniforms.uSpd.value = L.seaSpd || 1;
    const s = new THREE.Mesh(new THREE.PlaneGeometry(6000, 6000).rotateX(-Math.PI / 2), m); s.position.y = -0.4; this.group.add(s); this.dispose_.push(t, m, s.geometry);
  }
  makeClouds(rnd) {
    const m = modelMat({ px: 0.4 }), c = hex(this.L.night ? this.L.hor : 0xffffff), k = this.L.night ? 1.05 : 1.12; m.uniforms.uTint.value.set(c[0] / 255 * k, c[1] / 255 * k, c[2] / 255 * k); this.cm = m;
    const I = new THREE.InstancedMesh(propGeo('cloud'), m, 46), q = new THREE.Quaternion(), s = new THREE.Vector3(); I.frustumCulled = false;
    for (let i = 0; i < 46; i++) { const k = rnd.range(0.7, 2.4); I.setMatrixAt(i, new THREE.Matrix4().compose(tv.set(rnd.range(-1200, 1200), rnd.range(135, 260), rnd.range(-1200, 1200)), q.setFromAxisAngle(UP, rnd() * TAU), s.set(k, k * 0.8, k))); }
    this.group.add(I);
  }
  update(cam, t) {
    this.t = t; if (((this.fr = (this.fr || 0) + 1) % 5) !== 1) return;
    const fx = cam.matrixWorld.elements, dx = -fx[8], dy = -fx[9], dz = -fx[10], p = cam.position, far = (this.L.vis || 620) * 1.45;
    for (const id in this.types) { const I = this.inst[id]; let n = 0; for (const o of this.types[id]) { const x = o.x - p.x, y = o.cy - p.y, z = o.z - p.z, d = x * x + y * y + z * z, f = o.nc ? 170 : far; if (d > f * f || n >= I.instanceMatrix.count) continue; const a = x * dx + y * dy + z * dz; if (a < -o.r || (a < Math.sqrt(d) * 0.5 - o.r)) continue; I.setMatrixAt(n++, o.m); } I.count = n; I.instanceMatrix.needsUpdate = true; }
  }
  /** Nearest scenery surface to p. Returns {d, nx, ny, nz, o}, d <= 0 means contact. */
  scenery(p, rad, max = 7) {
    const list = this.hash.get(Math.floor(p.x / 48) * 1000 + Math.floor(p.z / 48)); let best = null, bd = max; if (!list) return null;
    for (const o of list) {
      const X = p.x - o.x, Z = p.z - o.z, Y = p.y - o.y; if (X * X + Z * Z > (o.r + max) ** 2) continue;
      const lx = (X * o.c - Z * o.n) / o.s, lz = (X * o.n + Z * o.c) / o.s, ly = Y / o.s;
      for (const b of colliders(o.id)) {
        let x = lx - b.x, y = ly - b.y, z = lz - b.z; if (x * x + y * y + z * z > (b.r + max / o.s) ** 2) continue;
        if (b.inv) { tv.set(x, y, z).applyMatrix4(b.inv); x = tv.x; y = tv.y; z = tv.z; }
        const ex = Math.abs(x) - b.hx, ey = Math.abs(y) - b.hy, ez = Math.abs(z) - b.hz, d = (Math.hypot(Math.max(ex, 0), Math.max(ey, 0), Math.max(ez, 0)) + Math.min(0, Math.max(ex, ey, ez))) * o.s - rad;
        if (d < bd) { bd = d; best = o; }
      }
    }
    return best && { d: bd, o: best };
  }
  dispose() { this.dispose_.forEach(d => d.dispose()); this.tm.dispose(); this.pm.dispose(); for (const k in this.mats) this.mats[k].dispose(); this.cm.dispose(); for (const k in this.inst) this.inst[k].dispose(); this.group.removeFromParent(); }
}
