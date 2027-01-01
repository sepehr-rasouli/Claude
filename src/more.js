// Unlimited Journey, flight school, weather, bird formations, daily letters and run goals.
// These are mixed into Game at the bottom of this file.
import * as THREE from 'three';
import { LANDS } from './lands.js';
import { boxGeo, modelMat, setDay, HIDE } from './gfx.js';
import { PROPS } from './models.js';
import { RNG, clamp, damp, smooth, lerp } from './util.js';

const V = () => new THREE.Vector3(), a = V(), b = V(), M = new THREE.Matrix4(), Q = new THREE.Quaternion(), S = V(), UP = V().set(0, 1, 0);

// ---------------------------------------------------------------- weather
export const SKIES = {
  clear: { name: 'Clear sky', desc: 'Calm air. Enjoy it' },
  rain: { name: 'Rain', desc: 'Bumpy air. All points +30%', rain: 1, gust: 1.1, vis: 440, k: 1.3, rough: 0.55 },
  fog: { name: 'Fog', desc: 'Short view. All points +30%', vis: 270, k: 1.3 },
  tail: { name: 'Tailwind', desc: 'The wind pushes you along the course', tail: 6 },
  therm: { name: 'Hot air', desc: 'Thermals everywhere. Climb for free', therm: 3 },
  storm: { name: 'Storm', desc: 'Rough air and rain. All points +60%', rain: 1.6, gust: 2, vis: 360, k: 1.6, rough: 1 },
};
const DRY = ['desert', 'volcano', 'neon', 'cosmos', 'frost', 'toy', 'arcade', 'reef', 'cogs'];
/** The land's look and air, changed by the weather. */
export function weather(L, id) { const w = SKIES[id]; if (!w || id === 'clear') return L; return { ...L, gust: L.gust + (w.gust || 0), vis: Math.min(L.vis || 620, w.vis || 9e9), hor: w.rain && !(L.night > 0.3) ? 0xaebccc : L.hor, sky: w.rain && !(L.night > 0.3) ? 0x5c7898 : L.sky, sunI: (L.sunI ?? 0.75) * (w.rain ? 0.7 : 1) }; }

// ---------------------------------------------------------------- the unlimited journey
/** Stage n of a journey: the next land, a little harder, with its own weather. Every fourth land hides a villain. */
const MIX = ['bubbles', 'bounce', 'route', 'wall', 'runaway', 'sway', 'roller', 'pulse'];
export function journeyDef(run) {
  const n = run.stage, land = (run.start + n) % LANDS.length, r = RNG(run.seed + n * 131), t = Math.min(1.1, 0.08 + n * 0.085), foe = n % 4 === 3 ? ['crow', 'toucan', 'egg', 'cuckoo', 'goose'][(n >> 2) % 5] : null, L = LANDS[land];
  let sky = n === 0 ? 'clear' : r.pick(['clear', 'rain', 'fog', 'tail', 'therm', n > 5 ? 'storm' : 'clear']); if ((sky === 'rain' || sky === 'storm') && DRY.includes(L.id)) sky = r.pick(['fog', 'tail', 'therm']);
  const ideas = n ? [MIX[(run.seed + n * 3) % MIX.length], ...(n > 4 ? [MIX[(run.seed + n * 3 + 1 + (n % 2)) % MIX.length]] : [])] : ['bubbles'];
  return { kind: 'journey', ideas, stage: n, land, seed: 31000 + run.seed + n * 131, closed: true, loop: 2700, curvy: Math.min(1, 0.4 + t * 0.6), gateR: lerp(10.5, 7.2, Math.min(1, t)), haz: Math.round(3 + 11 * Math.min(1, t)) + Math.min(8, Math.max(0, n - 10)), goal: foe ? Math.min(5, 2 + (n >> 2)) : 0, foe, bossy: !!foe && n > 6, t, therm: SKIES[sky].therm || 1, sky, day: 0.02, cycle: 1, need: Math.min(10, 6 + (n >> 1)), i: 600 + land, name: L.name };
}
export const CARRY = ['score', 'combo', 'comboT', 'maxCombo', 'slots', 'meter', 'got', 'trios', 'trioChain', 'virages', 'nears', 'crashes', 'gatesHit', 'loops', 'rolls', 'skimAll', 'swoops', 'tumbles', 'corks', 'form', 'dist', 'clean', 'maxHp', 'hp', 'bo', 'wind2', 'thermT', 'baseM', 'goals', 'goalsDone', 'dayT', 't', 'rushes', 'lands', 'ridge', 'passed'];

/** Goals during a journey: three at a time, each one raises the multiplier for the rest of the flight. */
const POOL = [
  ['got', n => `Collect ${n} treats`, 40, 25], ['trios', n => `Match ${n} trios`, 3, 1.6], ['virages', n => `${n} perfect virages`, 2, 1], ['nears', n => `${n} near misses`, 2, 1.2], ['skimAll', n => `Skim for ${n} s`, 5, 3], ['swoops', n => `${n} swoop${n > 1 ? 's' : ''}`, 1, 1], ['loops', n => `${n} loop${n > 1 ? 's' : ''}`, 1, 0.7],
  ['rolls', n => `${n} barrel rolls`, 2, 1.2], ['tumbles', n => `${n} tumble${n > 1 ? 's' : ''}`, 1, 0.8], ['form', n => `Fly in formation for ${n} s`, 4, 2], ['clean', n => `${n} m without a hit`, 900, 350], ['gatesHit', n => `Fly ${n} gates`, 5, 2],
];
const EASY = ['got', 'trios', 'gatesHit', 'clean'];
export const goalText = g => POOL.find(p => p[0] === g.k)[1](g.n);

// ---------------------------------------------------------------- flight school
/** Each lesson counts one skill against the clock. m: bronze, silver, gold. */
export const SCHOOL = [
  { id: 'trio', name: 'Colour sense', how: 'Collect three treats of one colour in a row. The glowing colour is the one you hold.', unit: 'trios', get: G => G.trios, m: [4, 7, 10], time: 45, land: 0 },
  { id: 'skim', name: 'Grass cutter', how: 'Fly within 5 metres of the ground. Skimming also refills your wings.', unit: 'seconds low', get: G => G.skimAll, m: [5, 10, 16], time: 45, land: 1, curvy: 0.3 },
  { id: 'roll', name: 'Barrel of fun', how: 'Steer hard and tap Dive to barrel roll. You cannot be hurt mid-roll.', unit: 'rolls', get: G => G.rolls, m: [8, 15, 24], time: 40, land: 2, curvy: 0.3 },
  { id: 'virage', name: 'Lean machine', how: 'Pink gates are tilted. Bank to match the lean as you pass.', unit: 'perfect virages', get: G => G.virages, m: [2, 4, 6], time: 60, land: 3, curvy: 1 },
  { id: 'therm', name: 'Lift club', how: 'Blue columns are rising air. Turn inside one to climb for free.', unit: 'seconds of lift', get: G => G.thermT, m: [4, 8, 13], time: 60, land: 4, therm: 7 },
  { id: 'swoop', name: 'Swoop there it is', how: 'Hold Dive, build speed, then pull up. The lower you go, the bigger the boost.', unit: 'swoops', get: G => G.swoops, m: [3, 6, 9], time: 50, land: 5, curvy: 0.3 },
  { id: 'loop', name: 'Round and round', how: 'Pull up and tap Dive to loop. You need speed first, so flap or swoop.', unit: 'loops', get: G => G.loops, m: [3, 6, 10], time: 50, land: 6, curvy: 0.3 },
  { id: 'near', name: 'Close shave', how: 'Pass hazards and scenery as closely as you dare.', unit: 'near misses', get: G => G.nears, m: [2, 5, 9], time: 60, land: 15, haz: 26 },
  { id: 'form', name: 'Birds of a feather', how: 'Fly beside the travelling geese. Their wings carry you, so you hardly tire.', unit: 'seconds in formation', get: G => G.form, m: [6, 13, 20], time: 60, land: 10, flocks: 1 },
  { id: 'tumble', name: 'Head over heels', how: 'Push down and tap Dive for a somersault. Leave room below you.', unit: 'tumbles', get: G => G.tumbles, m: [6, 12, 18], time: 40, land: 11, curvy: 0.3 },
  { id: 'cork', name: 'Corkscrew', how: 'Two barrel rolls the same way, one straight after the other.', unit: 'corkscrews', get: G => G.corks, m: [3, 7, 12], time: 45, land: 12, curvy: 0.3 },
  { id: 'ridge', name: 'Ridge rider', how: 'Wind climbs the slopes that face it. Follow the white wisps and rise with them.', unit: 'seconds of slope lift', get: G => G.ridge, m: [4, 9, 15], time: 60, land: 3, windy: 1, haz: 0, curvy: 0.8 },
];
export const schoolDef = k => { const q = SCHOOL[k]; return { kind: 'school', lesson: k, land: q.land, seed: 52000 + k * 71, closed: true, loop: 2600, curvy: q.curvy ?? 0.6, gateR: 11, haz: q.haz || 0, goal: 0, t: 0.15, therm: q.therm || 1, flocks: q.flocks, windy: q.windy, i: 700 + k, name: q.name, day: (k % 4) * 0.06 }; };
export const medal = (k, v) => SCHOOL[k].m.filter(n => v >= n).length;

// ---------------------------------------------------------------- models
const gooseBoxes = (() => { const s = [[0.95, 0.02, 0, 1.3, 0.12, 0.75, 0xf2f5fa], [1.85, 0.03, -0.08, 0.6, 0.1, 0.5, 0x3a4258]]; return [[0, -0.4, 0, 0.75, 0.72, 1.7, 0xf6f8fc], [0, 0.02, 1.05, 0.28, 0.3, 0.7, 0xe6ebf4], [0, 0.1, 1.55, 0.36, 0.36, 0.42, 0x3a4258], [0, 0.16, 1.86, 0.18, 0.13, 0.26, 0xffa02b], [0, -0.1, -1.05, 0.6, 0.12, 0.6, 0x3a4258], ...s, ...s.map(q => [-q[0], ...q.slice(1)])]; })();
const FONT = { A: '01110100011111110001', B: '11110100101111011110', C: '01111100001000001111', D: '11110100011000111110', E: '11111111101000011111', F: '11111111101000010000', G: '01111100001001101111', H: '10001111111000110001', I: '11111001000010011111', K: '10010111001010010010', L: '10000100001000011111', M: '11011101011010110001', N: '11001101011001110001', O: '01110100011000101110', P: '11110100011111010000', R: '11110100011111010010', S: '01111100000111011110', T: '11111001000010000100', U: '10001100011000101110', W: '10001101011010111011', Y: '10001011100010000100' };
const letterBoxes = ch => { const f = FONT[ch], o = []; for (let y = 0; y < 4; y++) for (let x = 0; x < 5; x++) if (f[y * 5 + x] === '1') o.push([(x - 2) * 0.62, (3 - y) * 0.8 - 1.2, 0, 0.62, 0.8, 0.6, 0xffd23b, 1]); return o; };
export const WORDS = ['CHICK', 'WINGS', 'CLUCK', 'NESTS', 'FLOCK', 'GLIDE', 'PERCH', 'ROOST', 'SWOOP', 'BEAKY', 'PLUME', 'FLUFF', 'SCOOP', 'CRISP', 'BREAD'];

// ---------------------------------------------------------------- Game methods
export const More = {
  /** No clock and no hearts to lose. */
  get calm() { const k = this.def.kind; return k === 'free' || k === 'school'; },
  get untimed() { const k = this.def.kind; return k === 'free' || k === 'journey'; },
  get portals() { const k = this.def.kind; return k === 'free' || k === 'journey'; },

  buildMore() {
    const D = this.def, W = this.world, Cc = W.course, len = Cc.len, r = RNG(D.seed + 313);
    // travelling geese
    this.flocks = []; if (D.flocks || !['race', 'demo', 'eggs', 'boss', 'chase', 'duel', 'endless'].includes(D.kind) && !D.foe && len > 1200) for (let q = D.flocks ? 160 : r.range(380, 620); q < len - 260; q += D.flocks ? 420 : r.range(850, 1300)) this.flocks.push({ s0: q, s: q, side: r.pick([-1, 1]) * r.range(3, 7), up: r.range(2, 6), on: 0, t: 0, form: 0, P: Array.from({ length: 5 }, V) });
    this.fkm = this.inst(gooseBoxes, this.flocks.length * 5, { px: 3, flap: [0.35, 8.5, 0.5] });
    // letters of the word of the day
    this.letters = []; const w = this.save.word; if (!['demo', 'school', 'race', 'duel'].includes(D.kind) && !D.twist && !this.bot) { const miss = [...w.w].map((_, i) => i).filter(i => !w.got.includes(i)), n = Math.min(miss.length, this.portals || D.kind === 'endless' ? 1 : 2); for (let k = 0; k < n; k++) { const i = miss.splice(Math.floor(Math.random() * miss.length), 1)[0], s = lerp(0.3, 0.8, n > 1 ? k : Math.random()) * len + r.range(-60, 60), p = Cc.off(s, r.range(-8, 8), r.range(0, 5), V()), m = new THREE.Mesh(boxGeo(letterBoxes(w.w[i])), modelMat({ px: 2 })); m.scale.setScalar(1.25); this.g.add(m); this.letters.push({ i, s, p, m, st: 0 }); } }
    if (this.portals) { this.nest.geometry.dispose(); this.nest.geometry = boxGeo(PROPS.portal.map(q => [q[0], q[1] - 6, ...q.slice(2)])); }
    const wx = SKIES[D.sky] || SKIES.clear; this.skyK = wx.k || 1; this.gfx.post.uniforms.uRain.value = wx.rain || 0; this.env.rough = (wx.rough || 0) + clamp(this.L.gust - 1) * 0.35; W.tail = wx.tail ? V() : null;
  },
  resetMore() {
    const D = this.def; Object.assign(this, { swoops: 0, tumbles: 0, corks: 0, form: 0, ridge: 0, dist: 0, clean: 0, baseM: 0, goals: [], goalsDone: 0, dayT: 0, lands: 1, portalOn: false, lastS: 0, stageM: 0, distT: 0, rollAt: -9, rollN: 0, draftT: 0, ridgeT: 0, passed: false, nestS: -1e9 });
    this.gates0 = 0; const len = this.world.course.len; for (const o of this.flocks) { o.s0 %= len; o.s = o.s0; o.on = 0; o.t = 0; o.form = 0; } for (let i = 0; i < this.fkm.instanceMatrix.count; i++) this.fkm.setMatrixAt(i, HIDE); this.letters.forEach(o => { o.s %= len; });
    if (D.kind === 'journey') this.fillGoals(); if (this.portals) this.nest.visible = false; this.lastDay = null; this.setSky();
  },
  setSky() { const D = this.def, d = (D.day || 0) + (D.cycle ? this.dayT / 250 : 0); if (this.lastDay != null && Math.abs(d - this.lastDay) < 0.0015) return; this.lastDay = d; setDay(this.L, d); },
  carry() { const o = {}; for (const k of CARRY) o[k] = this[k]; return JSON.parse(JSON.stringify(o)); },
  /** Continue a flight in the land behind the portal. */
  restore(o) {
    Object.assign(this, JSON.parse(JSON.stringify(o))); this.gates0 = this.gatesHit; this.lastS = this.s; const n = k => this.bo[k] || 0; this.f.up2.lungs += 3 * n('lungs'); const w = 1.125 ** n('wide'); for (const g of this.gates) { g.rx *= w; g.ry *= w; }
    for (let q = 0; q < n('calm'); q++) this.haz.filter(z => !z.off).forEach((z, i) => { if (i % 3 === 0) z.off = 1; }); if (n('shield')) this.shield = 30; this.inv = 2; this.setGates(); this.setSky();
  },
  fillGoals() { while (this.goals.length < 3) { const used = this.goals.map(g => g.k), P = POOL.filter(p => !(this.goals.length === 2 && !this.goals.some(g => EASY.includes(g.k)) && !EASY.includes(p[0])) && !used.includes(p[0]) && p[0] !== this.lastGoal && !(p[0] === 'form' && !this.flocks.length)), p = P[Math.floor(Math.random() * P.length)]; this.goals.push({ k: p[0], n: Math.round(p[2] + p[3] * Math.min(8, this.goalsDone / 2)), from: p[0] === 'clean' ? 0 : this[p[0]] }); if (p[0] === 'clean') this.clean = 0; } },
  prog(g) { return Math.max(0, Math.min(g.n, Math.floor(this[g.k] - g.from))); },
  letterGot(o) { o.st = 1; o.m.visible = false; const w = this.save.letter(o.i); this.au.trio(2); this.ui.buzz(50); this.gfx.fx.burst(o.p, 26, 16, 0.7, 0.9, [0xffd23b, 0xffffff], 0, this.f.vel); this.ui.banner([...w.w].map((c, i) => (w.got.includes(i) ? c : '_')).join(' '), 'goal'); if (w.prize) setTimeout(() => this.ui.toast?.(`Word complete! +${w.prize} corn coins`), 900); },

  /** Everything that happens on top of the classic rules, once per step. */
  stepMore(dt) {
    const f = this.f, D = this.def, W = this.world, Cc = W.course, len = Cc.len, live = this.state === 'play';
    if (W.tail) Cc.tan(this.s, W.tail).multiplyScalar(SKIES[D.sky].tail); if (!live) return;
    const ds = this.s - this.lastS; this.lastS = this.s; if (ds > 0 && ds < 40) { this.dist += ds; this.clean += ds; this.stageM += ds; this.distT += ds; } if (D.cycle) this.dayT += dt;
    if (this.crashes !== this.cr0) { this.cr0 = this.crashes; this.clean = 0; for (const g of this.goals) if (g.k === 'clean') g.from = 0; }
    // swoop: the reward for a dive that ends in a clean pull-out
    if (f.swoop != null) { const low = f.swoop < 10; f.swoop = null; this.swoops++; this.chain(2); f.boost = Math.max(f.boost, low ? 1 : 0.6); f.energy = Math.min(1, f.energy + (low ? 0.3 : 0.15)); this.charge(0.05); this.add(low ? 120 : 60, f.pos, low ? 'perfect' : 'good', low ? 'Low swoop!' : 'Swoop!'); this.style('swoop', 2); this.au.swoop(); this.ui.buzz(30); for (let k = 0; k < 14; k++) { const s = k % 2 ? 1 : -1; a.copy(f.pos).addScaledVector(f.right, s * 2); this.gfx.fx.add(a.x, a.y, a.z, f.vel.x * 0.5 + f.right.x * s * 7, f.vel.y * 0.4 + 2, f.vel.z * 0.5 + f.right.z * s * 7, 0.7, 0.6, 0xffffff, 0, 1.5); } }
    // slope lift: free height on the windward side of a hill
    if (f.lift > 1.25 && !f.trick) { this.ridge += dt; f.energy = Math.min(1, f.energy + dt * 0.16); if (this.ridgeT <= 0 && f.lift > 1.7) { this.ui.pop('Slope lift', f.pos, 'time'); this.ridgeT = 6; } if (Math.random() < dt * 26) this.gfx.fx.add(f.pos.x + (Math.random() - 0.5) * 12 + f.vel.x * 0.4, f.pos.y - 5, f.pos.z + (Math.random() - 0.5) * 12 + f.vel.z * 0.4, f.vel.x * 0.4, 9 + f.lift * 2, f.vel.z * 0.4, 0.4, 0.8, 0xffffff, 0, 0.3); } this.ridgeT -= dt;
    // geese, and the slipstream behind anything that flies ahead of you
    let dr = 0; for (const o of this.flocks) if (o.on || (this.s > o.s0 - 75 && this.s < o.s0 + 10)) this.stepFlock(o, dt, Cc, len) && (dr = 1); else if (D.closed && this.s > o.s0 + 120) o.s0 += len;
    for (const o of [this.rival, this.crow]) if (o && !(o.hp <= 0)) { a.copy(o.p).sub(f.pos); const l = a.dot(f.fwd); if (l > 3 && l < 22 && a.addScaledVector(f.fwd, -l).lengthSq() < 16) dr = Math.max(dr, 0.85); }
    f.draft += (dr - f.draft) * damp(dr ? 5 : 2, dt); if (dr === 0.85) { f.energy = Math.min(1, f.energy + dt * 0.12); if ((this.draftT += dt) > 0.5 && this.draftT < 9) { this.draftT = 9; this.ui.pop('Slipstream!', f.pos, 'time'); } } else this.draftT = Math.max(0, Math.min(this.draftT, 3) - dt);
    // hard turns squeeze vapour out of the air
    if (Math.abs(f.n) > 2.35 && Math.random() < dt * 50) { const s = Math.random() < 0.5 ? 1 : -1; a.copy(f.pos).addScaledVector(f.right, s * (1.2 + Math.random())).addScaledVector(f.up, 0.4); this.gfx.fx.add(a.x, a.y, a.z, f.vel.x * 0.75, f.vel.y * 0.75, f.vel.z * 0.75, 0.55, 0.35, 0xffffff, 0, 0.5); }
    for (const o of this.letters) { if (o.st) continue; if (D.closed && this.s > o.s + 60) o.s += len; a.copy(o.p).sub(f.pos); const l = a.length(); if (l < 12 && l > 0.1) o.p.addScaledVector(a, -Math.min(1, dt * 7)); if (l < 4.2) this.letterGot(o); }
    if (D.kind === 'school') { const v = SCHOOL[D.lesson].get(this), m = medal(D.lesson, v); if (m > this.goalN) { this.goalN = m; if (m < 3) { this.ui.banner(['Bronze!', 'Silver!'][m - 1], 'goal'); this.au.star(m); } else { this.nestHere(); this.end(true); } } if (this.time <= 0.02 && m && !this.done) { this.nestHere(); this.end(true); } return; }
    if (D.kind === 'journey') this.stepJourney(); if (this.portals) this.stepPortal();
  },
  nestHere() { const f = this.f; this.nestP.copy(f.pos).addScaledVector(f.vel, 0.25); this.nestP.y = Math.max(this.world.ground(this.nestP.x, this.nestP.z) + 5, this.nestP.y - 2); this.nest.position.copy(this.nestP); this.nest.visible = true; },
  stepFlock(o, dt, Cc, len) {
    const f = this.f; if (!o.on) { o.on = 1; o.t = 0; o.s = this.s + 34; o.form = 0; this.au.honk(); } o.t += dt; const gap = o.s - this.s, leave = o.t > 24 || gap < -40 || gap > 190 || o.form > 7; if (leave && o.on === 1) { o.on = 2; o.up0 = o.up; o.lt = 0; if (o.form > 7) { this.add(300, f.pos, 'perfect', 'Honorary goose!'); this.charge(0.3); this.au.honk(); this.ui.buzz(40); } }
    if (o.on === 2 && (o.lt += dt) > 5) { o.on = 0; o.s0 += this.def.closed ? len : 1e9; return false; }
    /* they hold a place just ahead of you: lining up sideways is the skill */ o.v = lerp(o.v || 27, clamp(f.V + (9 - gap) * 0.8, 15, 50), damp(2.5, dt)); o.s += o.v * dt; const up = o.up + (o.on === 2 ? o.lt * o.lt * 3 : 0) + Math.sin(this.clock * 0.9) * 1.2; let m = 1e9;
    for (let i = 0; i < 5; i++) { const row = (i + 1) >> 1, k = i % 2 ? 1 : -1; Cc.off(o.s - row * 3.6, o.side + k * row * 3.8, up + Math.sin(this.clock * 2 + i) * 0.3, o.P[i]); m = Math.min(m, o.P[i].distanceToSquared(f.pos)); }
    if (m > 81 || o.on === 2) return false; if (!(o.form > 0)) this.ui.pop('In formation', f.pos, 'time'); o.form += dt; this.form += dt; f.energy = Math.min(1, f.energy + dt * 0.4); this.comboT = Math.max(this.comboT, 1.5); if ((o.tick = (o.tick || 0) + dt) > 0.5) { o.tick = 0; this.add(20, null); this.charge(0.012); if (this.def.kind === 'stunt' && Math.floor(o.form * 2) === 5) this.style('formation', 2); } return true;
  },
  stepJourney() {
    if (this.distT > 100) { this.distT -= 100; this.score += Math.round(50 * this.mult * this.skyK); }
    for (let i = 0; i < 3; i++) { const g = this.goals[i]; if (!g || this.prog(g) < g.n) continue; this.lastGoal = g.k; this.goals.splice(i, 1); this.goalsDone++; if (this.baseM < 5) this.baseM++; this.score += 500; this.fillGoals(); this.ui.banner(this.baseM < 5 || this.goalsDone === 5 ? 'Goal done! Multiplier up' : 'Goal done! +500', 'goal'); this.au.power(); this.ui.buzz(45); break; }
    const best = this.save.d.far; if (best > 500 && !this.passed && this.dist > best) { this.passed = true; this.ui.banner('New distance record!', 'goal'); this.au.star(2); this.gfx.fx.burst(this.f.pos, 40, 20, 0.7, 1, [0xffd23b, 0xff5a7a, 0x4fd8ff], 0, this.f.vel); }
    if (!this.portalOn && !this.crow && (this.gatesHit - this.gates0 >= this.def.need || this.stageM > 2300)) this.placeNest();
  },
  stepPortal() {
    if (this.def.kind === 'free' && !this.portalOn && this.stageM > 1400) this.placeNest(); if (!this.portalOn) return; if (this.s > this.nestS + 40) return this.placeNest();
    const f = this.f, t = this.portT, q = a.copy(f.pos).sub(this.nestP).dot(t), p = b.copy(f.prev).sub(this.nestP).dot(t); if (Math.random() < 0.3) { const u = Math.random() * 6.28; this.gfx.fx.add(this.nestP.x + Math.cos(u) * 12 * t.z, this.nestP.y + Math.sin(u) * 9, this.nestP.z - Math.cos(u) * 12 * t.x, -Math.cos(u) * 9 * t.z, -Math.sin(u) * 7, Math.cos(u) * 9 * t.x, 0.8, 1, Math.random() < 0.5 ? 0x6fe8ff : 0xff8be0, 0, 0); }
    if (p < 0 && q >= 0 && a.lengthSq() < 15 * 15) { this.state = 'warp'; this.white = 1; this.au.rush(); this.ui.buzz(80); this.ui.warp?.(); }
  },
  /** In a journey the way out is a portal instead of a nest. */
  placePortal(s) { const Cc = this.world.course, t = this.portT = Cc.tan(s, this.portT || V()).setY(0).normalize(); if (!this.portalOn) { this.ui.banner('Portal open!', 'goal'); this.ui.hint(this.def.kind === 'free' ? 'Fly through to visit the next land, or stay here' : 'Fly through to the next land', 4); this.au.power(); } this.portalOn = true; this.nest.rotation.set(0, Math.atan2(t.x, t.z), 0); },

  drawMore(t) {
    let n = 0; for (const o of this.flocks) for (let i = 0; i < 5; i++, n++) { if (!o.on) { this.fkm.setMatrixAt(n, HIDE); continue; } const tn = this.world.course.tan(o.s, a); this.fkm.setMatrixAt(n, M.compose(o.P[i], Q.setFromAxisAngle(UP, Math.atan2(tn.x, tn.z)), S.set(1.15, 1.15, 1.15))); } if (n) this.fkm.instanceMatrix.needsUpdate = true;
    const p = this.gfx.cam.position; for (const o of this.letters) if (!o.st) { o.m.position.copy(o.p); o.m.position.y += Math.sin(t * 2.4 + o.i) * 0.4; o.m.rotation.y = Math.atan2(p.x - o.p.x, p.z - o.p.z) + Math.sin(t * 2) * 0.35; } this.setSky();
  },
};
