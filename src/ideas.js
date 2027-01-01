// One idea per level: things that change how a flight is played, not only how it looks.
// Each idea is built, reset, stepped and drawn here, and mixed into Game at the bottom of game.js.
import * as THREE from 'three';
import { boxGeo, modelMat, HIDE } from './gfx.js';
import { goldenEgg } from './models.js';
import { RNG, clamp, damp, lerp, smooth, hex, TAU } from './util.js';

const V = () => new THREE.Vector3(), a = V(), b = V(), M = new THREE.Matrix4(), Q = new THREE.Quaternion(), E = new THREE.Euler(), S = V(), C3 = new THREE.Color(), UP = V().set(0, 1, 0), FWD = V().set(0, 0, 1);
const tint = (m, i, h) => { const q = hex(h); m.setColorAt(i, C3.setRGB(q[0] / 255, q[1] / 255, q[2] / 255)); };
const GOLD = 0xffd23b;

export const IDEAS = {
  sway: { name: 'Swinging gates', tip: 'These gates swing. Aim for where they will be' },
  pulse: { name: 'Breathing gates', tip: 'The gates open and close. Time your pass' },
  wall: { name: 'Cracker walls', tip: 'Thread the hole, or smash through with a roll, an egg or a Rush' },
  roller: { name: 'Something is behind you', tip: 'Do not slow down. It is right behind you!' },
  route: { name: 'Secret route', tip: 'Small gold rings peel away from the course. Dare to follow?' },
  runaway: { name: 'Runaway gold', tip: 'A golden egg will bolt. Flap after it!' },
  bounce: { name: 'Bouncy drums', tip: 'Drop onto a drum and it throws you to the next one' },
  bubbles: { name: 'Balloon bunches', tip: 'Pop all five balloons in a bunch for a clean sweep' },
  order: { name: 'Special order', tip: 'Only the colours on the order count' },
  tail: { name: 'Tailwind', tip: 'The wind is with you. Ride it' }, fog: { name: 'Fog', tip: 'You will not see far. All points +30%' },
  therm: { name: 'Hot air', tip: 'Thermals everywhere. Circle up and dive down' }, storm: { name: 'Storm', tip: 'Rough air and rain. All points +60%' },
};
/** What chases you depends on the land. */
const ROLL = { frost: ['The avalanche', 0xf4f9ff, 0xcfe2f6], desert: ['The sandstorm', 0xe8b868, 0xc89048], volcano: ['The lava', 0xff6a1f, 0xffb03a], dino: ['The stampede', 0x8a7a5a, 0x6f9a50], spook: ['The ghost train', 0xb8ffe0, 0x7ad8c0] };
const rollOf = L => ROLL[L.id] || ['The rockslide', L.side, 0x8a8078];

const CW = 11, CHT = 7, CS = 3.3; // cracker walls: columns, rows, block size

export const Ideas = {
  has(k) { return !!this.def.ideas?.includes(k); },

  buildIdeas() {
    const D = this.def, W = this.world, Cc = W.course, len = Cc.len, r = RNG(D.seed + 909), L = this.L, straight = q => Math.abs(Cc.bankAt(q)) < 0.34;
    for (const g of this.gates) { g.b = g.pos.clone(); g.sw = (r() < 0.5 ? 1 : -1) * lerp(5, 7.5, Math.min(1, D.t)) * (D.kind === 'race' ? 0.8 : 1); g.ph = r() * TAU; g.pk = 1; }
    // --- brittle walls with one hole
    this.walls = []; if (this.has('wall')) for (let q = 200; q < len - 120; q += 15) {
      if (!straight(q) || q - (this.walls.at(-1)?.s ?? -300) < (D.kind === 'race' ? 330 : 260) || this.gates.some(z => Math.abs(z.s - q) < 26) || W.arches.some(z => Math.abs(z - q) < 62) || this.targets.some(z => Math.abs(z.s - q) < 44)) continue;
      const t = Cc.tan(q).clone().setY(0).normalize(), hx = r.int(-2, 2), hy = r.int(2, 4); this.walls.push({ s: q, p: Cc.at(q, V()), t, rt: V().crossVectors(t, UP).normalize(), hx, hy, on: [], st: 0, hole: V() }); }
    this.walls.forEach(w => w.hole.copy(this.cell(w, w.hx, w.hy)));
    const nb = this.walls.length * CW * CHT; this.wm = this.inst([[0, -CS / 2 + 0.06, 0, CS - 0.12, CS - 0.12, 2.2, 0xffffff], [0, -CS / 2 + 0.5, 0, CS - 1, CS - 1, 2.5, 0xe2e2e2]], nb, { px: 1.6 }); this.bits = [];
    for (let i = 0; i < nb; i++) tint(this.wm, i, [L.accent, 0xfff3dc, L.accent, 0xf3cf96][(i % CW + Math.floor(i / CW)) % 4]);
    // --- the thing behind you
    this.roll = this.has('roller') ? { s: 0, v: 0, name: rollOf(L)[0], gap: 99 } : null; this.rm = this.inst([[0, -1, 0, 2, 2, 2, 0xffffff], [0, -0.7, 0, 2.5, 1.4, 1.4, 0xe8e8e8], [0, -1.25, 0, 1.4, 2.5, 1.4, 0xf4f4f4]], this.roll ? 46 : 0, { px: 2 }); if (this.roll) for (let i = 0; i < 46; i++) tint(this.rm, i, rollOf(L)[1 + (i % 2)]);
    // --- a side road of small gold rings
    this.route = null; if (this.has('route')) for (let tr = 0; tr < 12 && !this.route; tr++) {
      const s0 = lerp(0.22, 0.6, r()) * len, k = r() < 0.5 ? 1 : -1, R = []; for (let i = 0; i < 7; i++) { const u = i / 6, p = Cc.off(s0 + i * 30, k * (10 + 24 * Math.sin(u * Math.PI)), 2 + 9 * Math.sin(u * Math.PI), V()); let h = 0; for (const [x, z] of [[0, 0], [7, 0], [-7, 0], [0, 7], [0, -7]]) h = Math.max(h, W.ground(p.x + x, p.z + z)); p.y = Math.max(p.y, h + 9); for (let q = 0; q < 12 && W.scenery(p, 5, 8)?.d < 3.5; q++) p.y += 2.5; R.push(p); }
      for (let pass = 0; pass < 2; pass++) { for (let i = 1; i < 7; i++) R[i].y = Math.max(R[i].y, R[i - 1].y - 9); for (let i = 5; i >= 0; i--) R[i].y = Math.max(R[i].y, R[i + 1].y - 9); }
      if (R[0].y - Cc.at(s0, a).y > 16 || R.some(p => Math.hypot(p.x, p.z) > 820)) continue; this.route = { s: s0, s0, R, n: 0, st: 0 };
    }
    const ring = Array.from({ length: 10 }, (_, i) => { const u = i / 10 * TAU; return [Math.cos(u) * 5, Math.sin(u) * 5 - 0.5, 0, 1.1, 1, 1, i % 2 ? 0xffe98a : GOLD, 1, [0, 0, u]]; }); this.rtm = this.inst(ring, this.route ? 7 : 0, { px: 2 });
    // --- drums on the ground, three in a row
    this.drums = []; if (this.has('bounce')) for (let q = 180; q < len - 190; q += r.range(230, 330)) { const row = []; for (let i = 0; i < 3; i++) { let best = null; for (let k = 0; k < 10; k++) { const p = Cc.off(q + i * 46 + r.range(-6, 6), r.range(-8, 8), 0, V()); p.y = W.h(p.x, p.z); if (p.y <= 0) p.y = 0; if (Cc.at(q + i * 46, a).y - p.y > 34 || W.scenery(b.copy(p).setY(p.y + 6), 5, 6)?.d < 3) continue; best = p; break; } if (best) row.push({ p: best, cd: 0, sq: 0 }); } if (row.length === 3) this.drums.push({ s: q, row, n: 0 }); }
    this.dm = this.inst([[0, 0, 0, 7, 3.2, 7, 0xe2574c], [0, 0.9, 0, 7.5, 0.7, 7.5, 0xffd86a], [0, 3.2, 0, 7.6, 1.1, 7.6, 0xfff6e2, 0.15], [0, 4.2, 0, 4.4, 0.25, 4.4, 0xff8a9a, 0.3]], this.drums.length * 3, { px: 1.6 });
    // --- balloons in bunches of five
    this.bunch = []; if (this.has('bubbles')) for (let q = 210; q < len - 110; q += r.range(150, 230)) { const k = r.int(0, 2), B = []; for (let i = 0; i < 5; i++) { const u = i - 2, p = k === 0 ? Cc.off(q + i * 11, Math.sin(i * 1.3) * 5, i * 0.9 - 1, V()) : k === 1 ? Cc.off(q + Math.abs(u) * 9, u * 2.7, Math.abs(u) * 1.4, V()) : Cc.off(q + i * 12, u * 3.2, Math.cos(u) * 3, V()); p.y = Math.max(p.y, W.ground(p.x, p.z) + 6); B.push({ p, st: 0 }); } this.bunch.push({ s: q, B, n: 0, c: r.int(0, 2) }); }
    this.bm = this.inst([[0, -1.3, 0, 2.3, 2.9, 2.3, 0xffffff, 0.1], [0, -0.85, 0, 2.8, 2, 2.8, 0xf2f2f2, 0.1], [0, -1.75, 0, 0.7, 0.5, 0.7, 0xdddddd], [0, -5, 0, 0.14, 3.3, 0.14, 0xffffff], [0.62, 0.4, 1.32, 0.5, 0.6, 0.2, 0xffffff, 1]], this.bunch.length * 5, { px: 2 }); this.bunch.forEach((o, i) => { for (let k = 0; k < 5; k++) tint(this.bm, i * 5 + k, L.tints[o.c]); });
    // --- a golden egg on the run
    this.runner = null; if (this.has('runaway')) { const m = new THREE.Mesh(boxGeo([...goldenEgg, [1.2, 0, -0.1, 1.6, 0.14, 0.8, 0xffffff, 0.4], [-1.2, 0, -0.1, 1.6, 0.14, 0.8, 0xffffff, 0.4]]), modelMat({ px: 3, flap: [0.5, 26, 0.9] })); m.scale.setScalar(1.7); m.visible = false; this.g.add(m); const at = []; for (let q = lerp(210, 330, r()); q < len - 330; q += r.range(520, 800)) at.push(q); if (!at.length) at.push(len * 0.35); this.runner = { m, at, k: 0, on: 0, s: 0, v: 0, t: 0, p: V() }; }
  },
  cell(w, x, y, o = V()) { return o.copy(w.p).addScaledVector(w.rt, x * CS).addScaledVector(UP, (y - 3) * CS); },

  resetIdeas() {
    const len = this.world.course.len; for (const g of this.gates) { g.pos.copy(g.b); g.pk = 1; }
    for (const w of this.walls) { w.s %= len; this.fillWall(w); } this.bits.length = 0; this.wallsGot = 0; if (this.roll) Object.assign(this.roll, { s: -95, v: 20, gap: 95, hitAt: -9, tick: 0 }); if (this.route) Object.assign(this.route, { s: this.route.s0, n: 0, st: 0 }); this.drums.forEach(o => { o.s %= len; o.n = 0; }); this.bunch.forEach(o => { o.s %= len; o.n = 0; o.B.forEach(q => (q.st = 0)); });
    if (this.runner) { Object.assign(this.runner, { k: 0, on: 0 }); this.runner.m.visible = false; this.runner.at = this.runner.at.map(q => q % len).sort((x, y) => x - y); } this.ideaHint = 0; this.bonus = 0; this.golden = false; this.party = null; this.drumN = 0; this.drumT = 0; this.half = null; this.halfUsed = false; this.routes = 0; this.gotOrder = [0, 0, 0]; this.dirtyIdeas = true;
  },
  fillWall(w) { w.st = 0; w.on = Array.from({ length: CW * CHT }, (_, i) => { const x = i % CW - 5, y = Math.floor(i / CW); return Math.hypot(x - w.hx, y - w.hy) > 1.6 ? 1 : 0; }); this.dirtyIdeas = true; },
  /** Knock blocks out of a wall. They keep their momentum and tumble. */
  smash(w, at, rad, v) { const i0 = this.walls.indexOf(w) * CW * CHT; let n = 0; w.on.forEach((on, i) => { if (!on) return; this.cell(w, i % CW - 5, Math.floor(i / CW), a); const d = a.distanceTo(at); if (d > rad) return; w.on[i] = 0; n++; this.bits.push({ i: i0 + i, p: a.clone(), v: b.copy(a).sub(at).setLength(6 + Math.random() * 9).addScaledVector(v, 0.5 + Math.random() * 0.5).clone().setY(b.y + 3 + Math.random() * 7), q: Math.random() * 6, w: (Math.random() - 0.5) * 11, t: 2.6 }); }); this.dirtyIdeas = true; return n; },
  /** An egg that meets a wall blows a hole in it. */
  eggWall(e) { for (const w of this.walls) { a.copy(e.p).sub(w.p); if (Math.abs(a.dot(w.t)) < 2.6 && Math.abs(a.dot(w.rt)) < CW * CS / 2 && Math.abs(a.y) < CHT * CS / 2) { const at = e.p.clone(); if (this.smash(w, at, 7.5, e.v)) { this.add(60, at, 'good', 'Crunch!'); return true; } } } return false; },

  stepIdeas(dt) {
    const f = this.f, D = this.def, W = this.world, Cc = W.course, len = Cc.len, T = this.clock, fx = this.gfx.fx, closed = D.closed;
    if (!this.ideaHint && this.t > 5 && D.ideas?.length && !this.bot) { this.ideaHint = 1; const k = D.ideas[0], I = IDEAS[k]; if (k !== 'order') this.ui.hint(I.tip, 4.5); }
    if (this.has('sway') || this.has('pulse')) { const sw = this.has('sway'), pu = this.has('pulse'); for (const g of this.gates) { if (g.st === 1) continue; if (sw) { const q = Math.sin(T * 0.95 + g.ph); g.vir ? g.pos.copy(g.b).addScaledVector(UP, q * g.sw * 0.45) : g.pos.copy(g.b).addScaledVector(g.right, q * g.sw); } if (pu) g.pk = 0.98 + 0.3 * Math.sin(T * 1.7 + g.ph); } }
    // walls
    for (const w of this.walls) {
      if (closed && this.s > w.s + 70) { w.s += len; this.fillWall(w); } if (w.st || Math.abs(this.s - w.s) > 40) continue; const q = a.copy(f.pos).sub(w.p).dot(w.t), p = b.copy(f.prev).sub(w.p).dot(w.t); if (!(p < -1.2 && q >= -1.2)) continue; w.st = 1;
      const x = a.dot(w.rt) / CS, y = a.y / CS + 3; if (Math.abs(x) > CW / 2 + 0.3 || y > CHT - 0.2) continue; const on = w.on[clamp(Math.round(y), 0, CHT - 1) * CW + clamp(Math.round(x) + 5, 0, CW - 1)], at = f.pos.clone();
      if (!on) { this.wallsGot++; this.chain(2); this.add(90, f.pos, 'perfect', 'Threaded!'); this.au.gate(1); this.ui.buzz(20); this.charge(0.07); this.style('wall', 2); continue; }
      const strong = f.rush > 0 || !!f.trick; this.smash(w, at, strong ? 8 : 5.5, f.vel); this.au.boom(); this.ui.buzz(70); this.shake = Math.max(this.shake, strong ? 0.7 : 0.9); fx.burst(at, 20, 16, 0.7, 0.8, [0xf3cf96, this.L.accent, 0xffffff], 8, f.vel);
      if (strong) { this.wallsGot++; this.chain(2); this.add(140, at, 'perfect', 'Smashed!'); this.style('wall', 2); } else { f.vel.multiplyScalar(0.74); this.combo = Math.floor(this.combo / 2); this.trioChain = 0; this.squash = 0.4; this.ui.pop('Crunch!', f.pos, 'bad'); }
    }
    for (const o of this.bits) { o.t -= dt; o.v.y -= 22 * dt; o.p.addScaledVector(o.v, dt); o.q += o.w * dt; const h = W.h(o.p.x, o.p.z) + 1.4; if (o.p.y < h && o.v.y < 0) { o.p.y = h; o.v.y *= -0.38; o.v.x *= 0.7; o.v.z *= 0.7; o.w *= 0.6; } }
    // the chase from behind
    const R = this.roll; if (R && !this.goalOpen) {
      const gap = R.gap = this.s - R.s, base = lerp(22.5, 27.5, Math.min(1, D.t)), want = this.t < 4 ? 20 : gap > 120 ? 36 : gap > 70 ? base + 3 : base; R.v += (want - R.v) * damp(1.6, dt); R.s += R.v * dt;
      if (gap < 45) { this.shake = Math.max(this.shake, 0.34 * smooth(45, 5, gap)); if ((R.tick -= dt) < 0) { R.tick = 0.9; this.au.boom(); this.ui.buzz(25); } for (let k = 0; k < 2; k++) if (Math.random() < dt * 40) { const c = rollOf(this.L)[1 + k]; fx.add(f.pos.x - f.vel.x * 0.25 + (Math.random() - 0.5) * 26, W.h(f.pos.x, f.pos.z) + 2 + Math.random() * 6, f.pos.z - f.vel.z * 0.25 + (Math.random() - 0.5) * 26, f.vel.x * 1.3, 5 + Math.random() * 8, f.vel.z * 1.3, 1.2, 0.9, c, 12, 0.4); } }
      if (gap < 3) { const y = f.pos.y - W.h(f.pos.x, f.pos.z); R.s = this.s - 75; R.v = 16; if (y < 55 && this.hit('Swept up!', 'roller')) { f.boost = Math.max(f.boost, 1.8); f.vel.y = Math.max(f.vel.y, 10); f.energy = 1; } }
    } else if (R) { R.s -= 12 * dt; R.gap = this.s - R.s; }
    // gold rings off the beaten track
    const Z = this.route; if (Z && !Z.st) { if (closed && this.s > Z.s + 260) { Z.s += len; Z.n = 0; this.dirtyIdeas = true; } const o = Z.R[Z.n]; if (o && Math.abs(this.s - Z.s) < 320 && o.distanceToSquared(f.pos) < 48) { Z.n++; this.dirtyIdeas = true; this.chain(2); f.boost = Math.max(f.boost, 0.7); f.energy = Math.min(1, f.energy + 0.25); this.au.trio(Z.n); this.ui.buzz(25); fx.burst(o, 16, 15, 0.6, 0.7, [GOLD, 0xffffff], 0, f.vel); if (Z.n === 7) { Z.st = 1; this.routes++; this.bonus += 30; this.slow = 0.4; this.add(700, f.pos, 'trio', 'Secret route!'); this.charge(0.5); if (this.hp < this.maxHp) this.hp++; this.au.power(); fx.burst(f.pos, 40, 22, 0.8, 1.1, [GOLD, 0xfff0a0, 0xffffff], 0, f.vel); } else this.add(40, f.pos, 'good', `Gold ring ${Z.n}/7`); } }
    // drums
    if ((this.drumT -= dt) < 0) this.drumN = 0; for (const o of this.drums) { if (closed && this.s > o.s + 200) o.s += len; for (const q of o.row) { q.sq = Math.max(0, q.sq - dt * 2.4); if ((q.cd -= dt) > 0 || Math.hypot(f.pos.x - q.p.x, f.pos.z - q.p.z) > 5.4 || f.pos.y > q.p.y + 9.6 || f.trick?.kind === 'loop') continue; q.cd = 1.5; q.sq = 1; f.vel.y = 20; f.pos.y = Math.max(f.pos.y, q.p.y + 6); f.boost = Math.max(f.boost, 0.6); f.energy = Math.min(1, f.energy + 0.3); this.squash = 0.5; this.drumN++; this.drumT = 3.6; this.chain(2); this.charge(0.06); this.au.bounce(this.drumN); this.ui.buzz(45); this.style('bounce', 2); fx.burst(a.copy(q.p).setY(q.p.y + 4.6), 14, 12, 0.6, 0.6, [0xfff6e2, 0xff8a9a], 10, f.vel); if (this.drumN === 3) { this.drumN = 0; this.add(300, f.pos, 'trio', 'Triple bounce!'); this.slow = 0.25; } else this.add(70, f.pos, 'good', 'Boing!'); } }
    // balloons
    for (const o of this.bunch) { if (closed && this.s > o.s + 110) { o.s += len; o.n = 0; o.B.forEach(q => (q.st = 0)); this.dirtyIdeas = true; } if (Math.abs(this.s - o.s - 20) > 70) continue; for (const q of o.B) { if (q.st || q.p.distanceToSquared(f.pos) > (f.rush > 0 ? 60 : 17)) continue; q.st = 1; o.n++; this.dirtyIdeas = true; this.au.popB(o.n); this.ui.buzz(14); this.chain(1); this.charge(0.02); fx.burst(q.p, 12, 13, 0.55, 0.5, [this.L.tints[o.c], 0xffffff], 6, f.vel); if (o.n === 5) { this.sweeps = (this.sweeps || 0) + 1; this.add(250, f.pos, 'perfect', 'Clean sweep!'); this.charge(0.12); this.au.trio(2); this.style('sweep', 3); } else this.add(25); } }
    // runaway gold
    const U = this.runner; if (U) {
      if (!U.on && this.s > U.at[U.k]) { U.at[U.k] += closed ? len : 1e9; U.k = (U.k + 1) % U.at.length; U.on = 1; U.t = 0; U.s = this.s + 30; U.v = f.V + 4; U.m.visible = true; this.ui.banner('Catch that egg!', 'rush'); this.au.peep(); }
      if (U.on) { U.t += dt; const gap = U.s - this.s; U.v += (clamp(f.V + (26 - gap) * 0.55, 18, lerp(29, 32.5, Math.min(1, D.t)) - Math.max(0, U.t - 7) * 0.8) - U.v) * damp(3, dt); U.s += U.v * dt; Cc.off(U.s, Math.sin(T * 1.5) * 7, Math.sin(T * 2.3) * 3 + (U.on === 2 ? (U.t - U.away) * 30 : 0), U.p); U.p.y = Math.max(U.p.y, W.ground(U.p.x, U.p.z) + 3); if (Math.random() < dt * 30) fx.add(U.p.x, U.p.y, U.p.z, 0, 0, 0, 0.5, 0.7, GOLD, 0, 0);
        const l = U.p.distanceTo(f.pos); if (U.on === 1 && l < 16 && l > 1) { a.copy(U.p).sub(f.pos).divideScalar(l); f.vel.addScaledVector(a, dt * 12); }
        if (U.on === 1 && l < 5.2) { U.on = 0; U.m.visible = false; this.caught = (this.caught || 0) + 1; this.bonus += 25; this.slow = 0.35; this.add(500, f.pos, 'trio', 'Gotcha!'); this.charge(0.35); this.au.trio(3); this.ui.buzz(80); fx.burst(U.p, 40, 20, 0.8, 1.1, [GOLD, 0xfff0a0, 0xffffff], 4, f.vel); this.spill(10); } else if (U.on === 1 && (U.t > 17 || gap < -12)) { U.on = 2; U.away = U.t; this.ui.pop('It got away', f.pos, 'bad'); } else if (U.on === 2 && U.t - U.away > 2) { U.on = 0; U.m.visible = false; } }
    }
    this.stepHalf();
  },
  /** Scatter treats ahead: loot from a thief, or the shell of a golden egg. Uses treats already passed. */
  spill(n) { const Cc = this.world.course, c = Math.floor(Math.random() * 3); let k = 0; for (const o of this.items) { if (k >= n) break; if (!(o.s < this.s - 25 || o.st === 2) || o.loot) continue; o.loot = o.s; o.s = this.s + 26 + k * 5.5; Cc.off(o.s, Math.sin(k * 1.1) * 4, Math.cos(k * 1.1) * 2.5, o.p); o.p.y = Math.max(o.p.y, this.world.ground(o.p.x, o.p.z) + 3); o.hue ??= o.col; o.col = (c + Math.floor(k / 3)) % 3; o.st = 0; tint(this.im, this.items.indexOf(o), this.golden ? GOLD : this.L.tints[o.col]); k++; } if (k) this.im.instanceColor.needsUpdate = true; },

  /** Halfway: one heart back, and a place to start again from. */
  stepHalf() {
    const D = this.def; if (this.half || this.halfUsed || D.i < 0 || D.i >= 60 || D.twist || this.done) return; const u = D.closed ? this.goalN / D.goal : this.s / this.world.course.len; if (u < 0.5 || D.closed && !D.goal || D.kind === 'race' && this.time < 5) return;
    const o = {}; for (const k of ['score', 'maxCombo', 'got', 'trios', 'virages', 'nears', 'crashes', 'gatesHit', 'loops', 'rolls', 'skimAll', 'swoops', 'tumbles', 'corks', 'form', 't', 's', 'goalN', 'time', 'goldGot', 'meter', 'bonus', 'golden', 'gotOrder', 'routes', 'wallsGot', 'thermT', 'dropped', 'ideaHint']) o[k] = this[k]; o.gotOrder = [...this.gotOrder];
    if (this.hp < this.maxHp) this.hp++; this.half = { o, tg: this.targets.map(q => q.st), gt: this.gates.map(g => [g.st, g.s, g.k]), crow: this.crow && this.crow.hp, lead: this.rival ? this.rival.s - this.s : 0 }; this.ui.feed?.('Halfway nest', 'good'); this.au.gate(1);
  },
  /** Carry on from the halfway nest after a loss. */
  rewind() {
    const H = this.half; this.reset(); this.half = H; this.halfUsed = true; Object.assign(this, H.o, { gotOrder: [...H.o.gotOrder] }); this.crashes = Math.max(1, this.crashes); const Cc = this.world.course, t = Cc.tan(this.s); this.f.reset(Cc.at(this.s, a), Math.atan2(t.x, t.z), 29); this.f.pos.y += 2; this.camDir.copy(t); this.camPos = null; this.lastS = this.s; if (this.bud) this.bud.p.copy(this.f.pos);
    this.targets.forEach((q, i) => (q.st = H.tg[i])); this.gates.forEach((g, i) => ([g.st, g.s, g.k] = H.gt[i])); this.time = Math.max(this.time, this.def.kind === 'race' ? 14 : this.limit * 0.42); this.hp = this.maxHp; if (this.crow) { this.crow.hp = H.crow; this.crow.s = this.s + 60; } if (this.rival) this.rival.s = this.s + Math.min(10, H.lead); if (this.roll) this.roll.s = this.s - 95; const L = Cc.len; if (this.def.closed) for (const l of [this.items, this.pows, this.haz, this.boosts, this.walls, this.drums, this.bunch]) for (const o of l) while (o.s < this.s - 60) o.s += L;
    if (this.runner) this.runner.at = this.runner.at.map(q => (q < this.s ? q + (this.def.closed ? L : 1e9) : q)).sort((x, y) => x - y); if (this.golden) this.paintGold(); this.rec = null; this.setGates(); this.setBeams(); this.dirtyIdeas = true;
  },

  // ---------------------------------------------------------------- special orders
  buildOrder() { const D = this.def; this.order = null; if (!this.has('order')) { return; } const r = RNG(D.seed + 41), n = [0, 0, 0]; this.items.forEach(o => n[o.col]++); const cols = [0, 1, 2].sort(() => r() - 0.5).slice(0, D.t > 0.55 ? 3 : 2), goal = (D.goal0 ??= D.goal), each = Math.max(5, Math.min(...cols.map(c => Math.floor(n[c] * 0.55)), Math.round(goal * (cols.length === 3 ? 0.27 : 0.36)))); this.order = [0, 0, 0]; cols.forEach(c => (this.order[c] = each)); D.goal = each * cols.length; },
  need(c) { return !this.order || this.gotOrder[c] < this.order[c]; },

  // ---------------------------------------------------------------- golden hour and the nest party
  /** The goal is met with course to spare: every treat left turns into a coin. */
  paintGold() { this.golden = true; this.items.forEach((o, i) => tint(this.im, i, GOLD)); this.im.instanceColor.needsUpdate = true; },
  /** Landing pulls the nearest treats into the nest, one chime each. */
  startParty() { const L = this.items.map((o, i) => ({ o, i, d: o.p.distanceToSquared(this.nestP) })).filter(q => q.o.st !== 2).sort((x, y) => x.d - y.d).slice(0, 18); this.party = L.map((q, k) => ({ ...q, t: 0.15 + k * 0.07, a: q.o.p.clone().lerp(this.nestP, q.d > 1600 ? 1 - 40 / Math.sqrt(q.d) : 0) })); this.partyN = 0; const n = L.length; this.score += n * 40; this.bonus += Math.ceil(n / 2); for (const q of this.party) q.o.st = 3; },
  stepParty(dt) { for (const q of this.party || []) { if (q.done) continue; q.t -= dt; const u = clamp(1 - q.t / 0.55); if (q.t > 0.55) { q.o.p.copy(q.a); continue; } q.o.p.lerpVectors(q.a, b.copy(this.nestP).setY(this.nestP.y + 1.5), u * u); q.o.p.y += Math.sin(u * Math.PI) * 9; if (u >= 1) { q.done = 1; q.o.st = 2; this.partyN++; this.au.collect(Math.min(15, this.partyN)); this.ui.buzz(10); this.gfx.fx.burst(b, 5, 9, 0.5, 0.5, [GOLD, this.L.tints[q.o.hue ?? q.o.col]], 6); } } },

  /** Live state of the third star, for the strip under the combo. */
  thirdNow() { const [k, n] = this.def.third || []; switch (k) { case 'trio': return [`Trios ${Math.min(n, this.trios)}/${n}`, this.trios >= n]; case 'virage': return [`Virages ${Math.min(n, this.virages)}/${n}`, this.virages >= n]; case 'near': return [`Near misses ${Math.min(n, this.nears)}/${n}`, this.nears >= n]; case 'loops': return [`Loops ${Math.min(n, this.loops)}/${n}`, this.loops >= n]; case 'clean': return [this.crashes ? 'Crashed' : 'No crashes', !this.crashes]; case 'time': { const s = Math.max(0, Math.floor(this.time - this.limit * n)); return [s ? `${s} s to spare` : 'Too slow', s > 0]; } case 'lead': { const d = this.rival ? Math.round(this.s - this.rival.s) : 0; return [`Lead ${Math.max(0, d)}/${n} m`, d >= n]; } } return ['', false]; },

  drawIdeas(t, dt) {
    if (this.has('sway') || this.has('pulse')) { let ch = false; for (let i = 0; i < this.gates.length; i++) { const g = this.gates[i]; if (g.st === 1 || i === this.next || Math.abs(g.s - this.s) > 420) continue; const k = g.k * g.pk / 10; M.makeBasis(a.copy(g.right).negate().multiplyScalar(g.rx * k), b.copy(g.up).multiplyScalar(g.ry * k), g.t).setPosition(g.pos); this.gm.setMatrixAt(i, M); ch = true; } if (ch) this.gm.instanceMatrix.needsUpdate = true; }
    if (this.walls.length && (this.dirtyIdeas || this.bits.length)) { if (this.dirtyIdeas) this.walls.forEach((w, k) => { Q.setFromUnitVectors(FWD, w.t); w.on.forEach((on, i) => this.wm.setMatrixAt(k * CW * CHT + i, on ? M.compose(this.cell(w, i % CW - 5, Math.floor(i / CW), a), Q, S.set(1, 1, 1)) : HIDE)); }); for (const o of this.bits) { const s = clamp(o.t * 2); this.wm.setMatrixAt(o.i, o.t > 0 ? M.compose(o.p, Q.setFromEuler(E.set(o.q, o.q * 0.7, 0)), S.set(s, s, s)) : HIDE); } this.bits = this.bits.filter(o => o.t > 0); this.wm.instanceMatrix.needsUpdate = true; }
    if (this.roll) { const R = this.roll, Cc = this.world.course, sh = R.gap < 190; for (let i = 0; i < 46; i++) { if (!sh) { this.rm.setMatrixAt(i, HIDE); continue; } const row = i % 3, s = R.s - row * 7 - (i * 7.3 % 6); if (!Cc.closed && s < 0 && i > 30) { this.rm.setMatrixAt(i, HIDE); continue; } const side = ((i * 5.17) % 1 + (i / 46)) % 1 * 64 - 32, p = Cc.off(s, side, 0, a), sc = 2.2 + (i * 1.7 % 2.6); p.y = Math.min(p.y + 6, this.world.h(p.x, p.z) + sc + Math.abs(Math.sin(t * 5 + i)) * 4 + row * 2.5); this.rm.setMatrixAt(i, M.compose(p, Q.setFromEuler(E.set(t * 6 + i, i, 0)), S.set(sc, sc, sc))); } this.rm.instanceMatrix.needsUpdate = true; }
    if (this.route) { const Z = this.route, Cc = this.world.course; for (let i = 0; i < 7; i++) { if (i < Z.n || Z.st) { this.rtm.setMatrixAt(i, HIDE); continue; } const n = Z.R[Math.min(6, i + 1)], p = Z.R[Math.max(0, i - 1)], k = 1 + (i === Z.n ? 0.12 * Math.sin(t * 7) : 0); this.rtm.setMatrixAt(i, M.compose(Z.R[i], Q.setFromUnitVectors(FWD, a.copy(n).sub(p).normalize()), S.set(k, k, k))); } this.rtm.instanceMatrix.needsUpdate = true; }
    if (this.drums.length) { this.drums.forEach((o, k) => o.row.forEach((q, i) => { const y = 1.15 - Math.sin(q.sq * 9) * q.sq * 0.45; this.dm.setMatrixAt(k * 3 + i, M.compose(q.p, Q.identity(), S.set(1.05 + q.sq * 0.12, y, 1.05 + q.sq * 0.12))); })); this.dm.instanceMatrix.needsUpdate = true; }
    if (this.bunch.length) { this.bunch.forEach((o, k) => o.B.forEach((q, i) => this.bm.setMatrixAt(k * 5 + i, q.st ? HIDE : M.compose(a.copy(q.p).setY(q.p.y + Math.sin(t * 2 + i + k) * 0.5), Q.setFromEuler(E.set(Math.sin(t * 1.3 + i) * 0.12, i, 0)), S.set(1.15, 1.15, 1.15))))); this.bm.instanceMatrix.needsUpdate = true; }
    if (this.runner?.on) { const U = this.runner; U.m.position.copy(U.p); this.world.course.tan(U.s, a); U.m.rotation.set(0, Math.atan2(a.x, a.z), Math.sin(t * 6) * 0.3); }
    this.dirtyIdeas = false;
  },
};
