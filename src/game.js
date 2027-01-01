// Rules, objectives, scoring, hazards, camera and presentation of a flight.
import * as THREE from 'three';
import { World, DS } from './world.js';
import { Flight, GRAV } from './flight.js';
import { LANDS, KIND } from './lands.js';
import { BUDDIES, ITEMS, POWER, HAZ, SKINS, TRAILS, makeChicken, poseChicken, chickBoxes, crowBoxes, goldenEgg, whiteEgg, foxTarget, nestBoxes, gateBoxes } from './models.js';
import { FOES } from './models2.js';
import { boxGeo, modelMat, Ribbon, HIDE, U } from './gfx.js';
import { Ideas } from './ideas.js';
import { More, SCHOOL, weather } from './more.js';
import { RNG, clamp, lerp, damp, smooth, wrapPi, hex, TAU } from './util.js';

const V = () => new THREE.Vector3(), a = V(), b = V(), c = V(), d = V(), M = new THREE.Matrix4(), Q = new THREE.Quaternion(), S = V(), C3 = new THREE.Color(), UP = new THREE.Vector3(0, 1, 0);
const setC = (m, i, h) => { const q = hex(h); m.setColorAt(i, C3.setRGB(q[0] / 255, q[1] / 255, q[2] / 255)); };
const CONF = [0xff5a7a, 0xffd23b, 0x4fd8ff, 0x7be36a, 0xc58bff];
export const PRAISE = ['Clucking great!', 'Egg-cellent!', 'Unbeakable!', 'Hen-credible!', 'Poultry in motion!', 'Wing-tastic!'];

/** Lucky feathers: Forever Flight upgrades. They stack, and last for one flight. */
export const FEATHERS = [
  { id: 'heart', name: 'Warm fluff', desc: 'One more heart, and all of them full', c: 0xff4563 }, { id: 'time', name: 'Long minute', desc: 'Every gate buys half a second more', c: 0xffc629 }, { id: 'wide', name: 'Open doors', desc: 'All gates grow by an eighth', c: 0x4fd8ff }, { id: 'magnet', name: 'Hungry beak', desc: 'Treats come from much further away', c: 0xff8a2b }, { id: 'score', name: 'Show-off', desc: 'Everything scores a quarter more', c: 0xb57bff },
  { id: 'rush', name: 'Hot blood', desc: 'Cluck Rush charges half as fast again', c: 0xff5a1f }, { id: 'lungs', name: 'Deep breath', desc: 'Many more flaps before you tire', c: 0x7be36a }, { id: 'shield', name: 'Eggshell', desc: 'A shield now, and again every 8 gates', c: 0xdfe8fa }, { id: 'trio', name: 'Sweet tooth', desc: 'Every trio buys a second', c: 0xff8be0 }, { id: 'calm', name: 'Clear skies', desc: 'A third of the hazards leave', c: 0x9adcff },
];
const FLAPS = { hawk: [0.5, 9, 0.4], vulture: [0.6, 6, 0.4], moth: [0.4, 18, 0.5], bat: [0.6, 17, 0.6], stork: [0.6, 7, 0.35], ptero: [0.5, 6, 0.35] };

export class Game {
  constructor(gfx, audio, save) {
    this.gfx = gfx; this.au = audio; this.save = save; this.f = new Flight(); this.inp = { x: 0, y: 0, tuck: false, flap: false }; this.state = 'idle'; this.t = 0; this.clock = 0;
    this.ui = { pop() {}, banner() {}, hint() {}, end() {}, buzz() {} };
    this.rib = [new Ribbon(), new Ribbon()]; this.rib.forEach(r => gfx.scene.add(r.mesh)); this.camDir = V().set(0, 0, 1); this.shake = 0; this.camRoll = 0; this.hist = [];
    this.marker = new THREE.Mesh(boxGeo([[5, 0, 0, 1.2, 0.4, 5, 0xff3d4f, 1], [-5, 0, 0, 1.2, 0.4, 5, 0xff3d4f, 1], [0, 0, 5, 5, 0.4, 1.2, 0xff3d4f, 1], [0, 0, -5, 5, 0.4, 1.2, 0xff3d4f, 1], [0, 0, 0, 1.2, 0.4, 1.2, 0xffffff, 1]]), modelMat()); this.marker.visible = false; gfx.scene.add(this.marker);
    this.bubble = new THREE.Mesh(new THREE.IcosahedronGeometry(2.1, 1), new THREE.MeshBasicMaterial({ color: 0x7fe0ff, transparent: true, opacity: 0.28, depthWrite: false })); this.bubble.visible = false; gfx.scene.add(this.bubble);
    this.setSkin();
  }
  setSkin() { if (this.bird) this.gfx.scene.remove(this.bird); this.trail = TRAILS.find(t => t.id === this.save.d.trail) || TRAILS[0]; this.bird = makeChicken(this.save.look, 1.12); this.bird.matrixAutoUpdate = false; this.gfx.scene.add(this.bird); this.setBuddy(); }
  setBuddy() { const o = BUDDIES.find(b => b.id === this.save.d.bud) || BUDDIES[0], lv = this.save.budLevel(o.id); if (this.bud) { this.gfx.scene.remove(this.bud.m); this.bud.m.geometry.dispose(); this.bud.m.material.dispose(); } const m = new THREE.Mesh(boxGeo(o.boxes), modelMat({ px: 5, flap: [0.42, 21, 0.9] })); m.scale.setScalar(0.72 + lv * 0.09); this.bud = { id: o.id, lv, m, p: this.f.pos.clone(), cd: 3, job: null, ang: 0, happy: 0 }; this.gfx.scene.add(m); }

  // ------------------------------------------------------------------ setup
  load(def) {
    if (this.world && this.def === def) return this.reset();
    this.clear(); this.def = def; const tw = def.twist; this.L = LANDS[def.land]; if (tw?.gust) this.L = { ...this.L, gust: this.L.gust * tw.gust + 1 }; if (tw?.night) this.L = { ...this.L, night: 0.95, sky: 0x0c1238, hor: 0x3a4a80, hill: 0x1c2850, amb: 0x7080b8, gnd: 0x3a4468, sunC: 0xb0c8ff, sunI: 0.34, vis: Math.min(480, this.L.vis || 620) };
    if (def.windy) this.L = { ...this.L, wind: [6, 0, 5] }; this.L = weather(this.L, def.sky);
    this.world = new World(this.L, { seed: def.seed, len: def.len, curvy: def.curvy, closed: def.closed, loop: def.loop, noArch: def.foe || def.kind === 'chase' || def.kind === 'boss', low: def.kind === 'eggs' ? 16 : 13 });
    this.gfx.scene.add(this.world.group); this.env = { ground: (x, z) => this.world.ground(x, z), wind: (p, o) => this.world.wind(p, o), assist: true };
    this.g = new THREE.Group(); this.gfx.scene.add(this.g); this.buildCourse(); this.reset();
  }
  clear() { this.world?.dispose(); this.g?.removeFromParent(); this.g?.traverse(o => { o.geometry?.dispose(); o.material?.dispose?.(); o.dispose?.(); }); this.world = null; }
  inst(boxes, n, opt) { const m = new THREE.InstancedMesh(boxGeo(boxes), modelMat(opt || { px: 3 }), Math.max(1, n)); m.frustumCulled = false; for (let i = 0; i < n; i++) m.setMatrixAt(i, HIDE); if (!n) m.count = 0; this.g.add(m); return m; }

  buildCourse() {
    const D = this.def, W = this.world, Cc = W.course, L = this.L, rnd = RNG(D.seed + 5), len = Cc.len, race = D.kind === 'race' || D.kind === 'endless', fast = race || D.kind === 'school' || D.kind === 'journey' || D.kind === 'duel' || D.kind === 'stunt' || D.kind === 'boss';
    // gates: bends get tilted slots matched to the ideal bank, straights get rings
    this.gates = []; let s = 95; const gap = race ? 105 : fast ? 130 : 175;
    while (s < len - 70) {
      let q = s, bk = 0; for (let u = s - 25; u <= s + 25; u += 10) if (Math.abs(Cc.bankAt(u)) > Math.abs(bk) + 0.03) { bk = Cc.bankAt(u); q = u; }
      const vir = Math.abs(bk) > 0.5; if (!vir) q = s; if (W.arches.some(z => Math.abs(z - q) < 26)) { s += 20; continue; }
      const t = Cc.tan(q), pos = Cc.at(q, V()), roll = vir ? clamp(bk, -0.95, 0.95) : 0, right = V().crossVectors(t, UP).normalize(), up = V().crossVectors(right, t);
      const u2 = up.clone().multiplyScalar(Math.cos(roll)).addScaledVector(right, Math.sin(roll)), r2 = V().crossVectors(t, u2);
      this.gates.push({ s: q, pos, t, up: u2, right: r2, roll, vir, rx: D.gateR * (vir ? 1.3 : 1), ry: D.gateR * (vir ? 0.66 : 1), k: 1, st: 0 }); s = q + gap + rnd.range(-15, 20);
    }
    this.gm = this.inst(gateBoxes(1, 1).map(q => [q[0] * 10, (q[1] + 0.45) * 10 - 0.45, q[2], q[3] * 10 - 4.4, q[4], q[5], q[6], q[7], q[8]]), this.gates.length, { px: 1 });
    // collectibles: coloured lanes, waves and helices with runs of three
    this.items = []; const put = (s, sx, up, col) => { const p = Cc.off(s, sx, up, V()); p.y = Math.max(p.y, W.h(p.x, p.z) + 3); this.items.push({ p, b: p.clone(), s, col, ph: this.items.length * 0.7, st: 0 }); };
    s = 45; let last = 0;
    while (s < len - 50) {
      const k = rnd(), tl = [0, 1, 2].sort(() => rnd() - 0.5), n0 = this.items.length;
      if (k < 0.24 && D.i !== 0) { const cols = tl, n = rnd.pick([3, 6]); for (let i = 0; i < n; i++) [-8.5, 0, 8.5].forEach((o, j) => put(s + i * 8, o, 0, i < 3 ? cols[j] : cols[(j + 1) % 3])); s += n * 8; }
      else if (k < 0.34) { const n = 12; for (let i = 0; i < n; i++) put(s + i * 8, Math.sin(i * 0.8) * 2, Math.cos(i / (n - 1) * TAU) * 7 - 1, tl[Math.floor(i / 3) % 3]); s += n * 8; } /* a dive and a pull-out */
      else if (k < 0.43) { const n = 9; for (let i = 0; i < n; i++) for (const q of [0, 1]) put(s + i * 8, Math.cos(i * 0.7 + q * Math.PI) * 6.5, Math.sin(i * 0.7 + q * Math.PI) * 3, tl[q]); s += n * 8; } /* two strands, two colours */
      else if (k < 0.52) { const n = 12; for (let i = 0; i < n; i++) put(s + i * 7, (Math.abs(i % 6 - 3) - 1.5) * 6, 1, tl[Math.floor(i / 3) % 3]); s += n * 7; }
      else if (k < 0.66) { const n = 9, w = rnd.pick([-1, 1]); for (let i = 0; i < n; i++) put(s + i * 8, Math.sin(i / n * TAU) * 6 * w, Math.sin(i / n * Math.PI) * 4, tl[Math.floor(i / 3)]); s += n * 8; }
      else if (k < 0.8) { const n = 12; for (let i = 0; i < n; i++) put(s + i * 6, Math.cos(i * 0.6) * 5, Math.sin(i * 0.6) * 4, tl[Math.floor(i / 3) % 3]); s += n * 6; }
      else { const n = 6, o = rnd.range(-7, 7), h = rnd.range(-3, 5); for (let i = 0; i < n; i++) put(s + i * 7, o, h, tl[Math.floor(i / 3)]); s += n * 7; }
      if (race && rnd() < 0.5) this.items.length = n0; s += rnd.range(22, race ? 60 : 38);
    }
    if (D.kind === 'harvest') D.goal = Math.min(D.goal, Math.floor(this.items.length * 0.5));
    this.buildOrder();
    this.im = this.inst(ITEMS[L.item], this.items.length); this.items.forEach((o, i) => setC(this.im, i, L.tints[o.col]));
    // power-ups
    const kinds = Object.keys(POWER); this.pows = []; for (let q = 260; q < len - 80; q += rnd.range(260, 380)) this.pows.push({ k: rnd.pick(kinds), s: q, p: Cc.off(q, rnd.range(-9, 9), rnd.range(1, 7), V()), st: 0 });
    this.pows.forEach(o => { o.m = new THREE.Mesh(boxGeo(POWER[o.k]), modelMat({ px: 4 })); o.m.scale.setScalar(1.5); this.g.add(o.m); });
    // hidden golden egg, off the beaten track and close to the ground
    this.gold = null; if (D.i >= 0 && D.i < 100) { let p; for (let k = 0; k < 40; k++) { p = Cc.off(rnd.range(0.25, 0.8) * len, rnd.pick([-1, 1]) * rnd.range(38, 70), 0, V()); p.y = W.ground(p.x, p.z) + 6; if (p.y < Cc.at(Cc.near(p, len * 0.5, len / 2).s, a).y + 14 && !(W.scenery(p, 5, 8)?.d < 6)) break; } this.gold = { p, m: new THREE.Mesh(boxGeo(goldenEgg), modelMat({ px: 3 })), st: 0 }; this.gold.m.scale.setScalar(1.6); this.g.add(this.gold.m); }
    // targets
    this.targets = []; const beam = [];
    if (D.kind === 'rescue') for (let i = 0; i < D.goal; i++) { const q = lerp(140, len - 130, D.goal > 1 ? i / (D.goal - 1) : 0.5) + rnd.range(-20, 20), p = Cc.off(q, (i % 2 ? 1 : -1) * (L.carve ? rnd.range(8, 15) : rnd.range(12, 24)), 0, V()); p.y = Math.max(W.ground(p.x, p.z) + 7, p.y - rnd.range(2, 9)); for (let k = 0; k < 20 && W.scenery(p, 6, 8)?.d < 3; k++) p.y += 2; this.targets.push({ p, s: q, st: 0 }); beam.push(p); }
    if (D.kind === 'eggs') { const n = Math.ceil(D.goal * 1.7); for (let i = 0; i < n; i++) { let q = lerp(150, len - 100, i / (n - 1)), p; for (let k = 0; k < 12; k++) { p = Cc.off(q + rnd.range(-25, 25), rnd.range(-9, 9), 0, V()); let hi = 0, lo = 99; for (const [x, z] of [[4, 4], [-4, 4], [4, -4], [-4, -4]]) { const h = W.h(p.x + x, p.z + z); hi = Math.max(hi, h); lo = Math.min(lo, h); } p.y = hi + 0.1; if (hi - lo < 4 && !(W.scenery(a.copy(p).setY(p.y + 4), 5, 6)?.d < 4)) break; } this.targets.push({ p, s: q, st: 0 }); beam.push(p); } }
    this.tm = this.inst(D.kind === 'eggs' ? foxTarget : chickBoxes, this.targets.length, D.kind === 'eggs' ? { px: 3 } : { px: 3, flap: [0.38, 17, 0.8] });
    this.eggm = this.inst(whiteEgg, 8); this.eggs = Array.from({ length: 8 }, () => ({ p: V(), v: V(), on: 0 }));
    // hazards
    const [hz, mode] = L.haz; this.haz = []; for (let i = 0; i < D.haz; i++) { const q = lerp(230, len - 90, (i + 0.5) / D.haz) + rnd.range(-25, 25), o = { s: q, mode, b: Cc.off(q, mode === 'geyser' ? rnd.range(-7, 7) : rnd.range(-5, 5), 0, V()), p: V(), prev: V(), ph: rnd() * TAU, w: rnd.range(0.8, 1.3) * (1 + D.t * 0.5) * rnd.pick([-1, 1]), r: rnd.range(9, 16), st: 0, t: Cc.tan(q) }; o.g = mode === 'geyser' ? W.h(o.b.x, o.b.z) - 3 : 0; if (mode === 'bolt') { Cc.off(q, rnd.pick([-1, 1]) * rnd.range(4, 15), 0, o.b); o.w = rnd.range(0.85, 1.15); } this.haz.push(o); }
    this.hm = this.inst(HAZ[hz], this.haz.length + 6, { px: 2, flap: FLAPS[hz] }); this.hzCol = HAZ[hz][0][6];
    if (D.kind === 'chase' || D.kind === 'boss' || D.foe) { const boss = D.kind === 'boss' || !!D.bossy; this.crow = { boss, p: V(), s: 0, v: 30, hp: D.goal, inv: 0, sh: 0, m: new THREE.Mesh(boxGeo(FOES[D.foe] || crowBoxes), modelMat({ px: 4, flap: [D.foe === 'goose' ? 0.95 : 0.6, 11, D.foe === 'goose' ? 0.32 : 0.45] })) }; this.crow.m.scale.setScalar(boss ? 2.3 : 1.5); if (boss) { this.crow.ring = new THREE.Mesh(boxGeo(FOES.shield), modelMat({ px: 3 })); this.crow.ring.scale.setScalar(1.7); this.g.add(this.crow.ring); } this.g.add(this.crow.m); } else this.crow = null;
    // rising air, boost rings, and a rival or your own ghost
    const r2 = RNG(D.seed + 77), th = Math.max(L.therm || 0, D.therm || 0); this.therms = []; this.boosts = []; if (th && D.kind !== 'demo') { for (let q = 330; q < len - 120; q += r2.range(300, 460) / Math.sqrt(th)) { const p = Cc.off(q, r2.pick([-1, 1]) * r2.range(15, 24), 0, V()); p.y = W.ground(p.x, p.z); this.therms.push({ s: q, p }); } for (let q = 190; q < len - 130; q += 20) if (Math.abs(Cc.bankAt(q)) < 0.2 && Math.abs(Cc.bankAt(q + 40)) < 0.45 && q - (this.boosts.at(-1)?.s ?? -200) > 330 && !this.gates.some(z => Math.abs(z.s - q) < 24)) this.boosts.push({ s: q, p: Cc.off(q, r2.range(-4, 4), r2.range(-2, 3), V()), t: Cc.tan(q), cd: 0 }); }
    this.bom = this.inst([0, 1, 2].flatMap(i => [[2.1, -0.4, i * 1.7 - 2.6, 5, 0.9, 0.9, 0x5ff0a0, 1, [0, 0.62, 0]], [-2.1, -0.4, i * 1.7 - 2.6, 5, 0.9, 0.9, 0x5ff0a0, 1, [0, -0.62, 0]]]), this.boosts.length, { px: 2 }); this.boosts.forEach((o, i) => this.bom.setMatrixAt(i, M.compose(o.p, Q.setFromUnitVectors(S.set(0, 0, 1), o.t), S.set(1, 1, 1))));
    this.rival = null; if (D.kind === 'duel') { this.rival = { p: V(), s: 0, v: 30, m: makeChicken({ ...SKINS[1], body: 0x7a2f3a, wing: 0x4a1f38, tip: 0x2fa8a0, comb: 0xff3d4f, hat: 'none' }, 1.35) }; this.g.add(this.rival.m); }
    this.ghost = null;
    // nest and light beams
    this.nest = new THREE.Mesh(boxGeo(nestBoxes()), modelMat({ px: 1.4 })); this.g.add(this.nest); this.nestP = V();
    this.beamM = new THREE.ShaderMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide, blending: THREE.AdditiveBlending, uniforms: { uTime: U.uTime, c: { value: V().set(1, 0.85, 0.35) } }, vertexShader: 'varying vec2 u;void main(){u=uv;\n#ifdef USE_INSTANCING\nvec4 p=instanceMatrix*vec4(position,1.);\n#else\nvec4 p=vec4(position,1.);\n#endif\ngl_Position=projectionMatrix*viewMatrix*modelMatrix*p;}', fragmentShader: 'varying vec2 u;uniform float uTime;uniform vec3 c;void main(){float a=(1.-u.y)*.34*(.7+.3*step(.5,fract(u.y*9.-uTime*.7)));gl_FragColor=vec4(c*floor(a*14.)/14.,1.);}' });
    const cyl = new THREE.CylinderGeometry(1, 1, 1, 8, 1, true).translate(0, 0.5, 0); this.beams = new THREE.InstancedMesh(cyl, this.beamM, beam.length + 2); this.beams.frustumCulled = false; this.g.add(this.beams); const tm2 = this.beamM.clone(); tm2.uniforms.uTime = U.uTime; tm2.uniforms.c.value.set(0.26, 0.55, 0.7); this.thm = new THREE.InstancedMesh(cyl, tm2, Math.max(1, this.therms.length)); this.thm.frustumCulled = false; this.thm.count = this.therms.length; this.therms.forEach((o, i) => this.thm.setMatrixAt(i, M.compose(o.p, Q.identity(), S.set(11, 95, 11)))); this.g.add(this.thm);
    this.buildMore(); this.buildIdeas();
    // floating course arrows on sharp bends
    const ch = []; for (let q = 60; q < len - 40; q += 14) if (Math.abs(Cc.bankAt(q)) > 0.62) ch.push(q); this.chm = this.inst([[1.1, 0, -0.9, 0.8, 0.4, 3, 0xffffff, 1, [0, -0.75, 0]], [-1.1, 0, -0.9, 0.8, 0.4, 3, 0xffffff, 1, [0, 0.75, 0]]], ch.length); ch.forEach((q, i) => { const s = Math.sign(Cc.bankAt(q)), p = Cc.off(q, -s * (D.gateR + 9), -1, V()), t = Cc.tan(q), r = b.crossVectors(t, UP).normalize().multiplyScalar(s), dir = V().copy(t).add(r).normalize(); p.y = Math.max(p.y, W.h(p.x, p.z) + 2); this.chm.setMatrixAt(i, M.compose(p, Q.setFromUnitVectors(S.set(0, 0, 1), dir), S.set(1.6, 1.6, 1.6))); setC(this.chm, i, L.accent); });
  }

  reset() {
    const D = this.def, Cc = this.world.course, u = this.save.d.up, pk = k => this.save.perk(k), L = Cc.len, t = Cc.tan(0);
    Object.assign(this.f.up2, { turn: u.wings + pk('turn') * 1.5, lungs: u.lungs + pk('lungs') * 1.5, speed: u.speed + pk('speed'), rush: u.rush, fast: D.twist?.fast || 0 }); this.f.reset(Cc.at(0, a), Math.atan2(t.x, t.z), 28); this.f.pos.y += 2;
    const gh = D.kind === 'race' && !D.twist && !this.bot && this.save.d.ghost[D.i]; if (gh) { const m = this.ghost?.m || makeChicken(this.save.look, 1.12, { ghost: 1 }); this.g.add(m); m.visible = false; this.ghost = { ...gh, m }; }
    this.s = 0; this.score = 0; this.combo = 0; this.comboT = 0; this.maxCombo = 0; this.slots = []; this.meter = 0; this.got = 0; this.goalN = 0; this.trios = 0; this.trioChain = 0; this.virages = 0; this.nears = 0; this.crashes = 0; this.gatesHit = 0; this.loops = 0; this.rolls = 0; this.goldGot = false; this.skimT = 0; this.skimAll = 0; this.dropped = 0; this.lap = 0;
    this.maxHp = D.twist?.hp || 3 + Math.floor((u.fluff + 1) / 2) + pk('heart'); this.inv = 0; this.magnet = 0; this.shield = pk('shield') ? 45 : 0; this.double = 0; this.wind = 0; this.thermT = 0; this.last = ''; this.rec = []; this.recT = 0; this.eggCd = 0; this.tuckT = 9; this.nearO = null; this.nearCd = new Map(); this.next = 0; this.t = 0; this.endT = 0; this.hist.length = 0; this.ev = []; this.goBack = false; this.ext = 0;
    this.limit = { harvest: L / 21 + 22, rescue: L / 19.5 + 32, eggs: L / 19.5 + 28, race: 15 + D.t * 4, chase: 105 + D.t * 38, boss: 130 + D.t * 48, stunt: 92 + D.t * 42, duel: L / 18 + 25, endless: 20, school: SCHOOL[D.lesson]?.time }[D.kind] || 99; this.limit = (this.limit + pk('time') * 8) * (D.twist?.time || 1); this.helped = !this.bot && this.save.helps(D); if (this.helped) { this.maxHp++; this.limit *= 1.15; } this.bo = {}; this.wind2 = false; this.mash = null; this.slow = 0; this.squash = 0; for (const g of this.gates) { g.rx = g.r0?.[0] ?? g.rx; g.ry = g.r0?.[1] ?? g.ry; g.r0 = [g.rx, g.ry]; } this.haz.forEach(o => (o.off = 0)); if (this.bud) { this.setBuddy(); this.bud.p.copy(this.f.pos).addScaledVector(t, -3); } this.time = this.limit; this.hp = this.maxHp; this.done = false; this.hurt = 0; this.white = 0; this.beepAt = 5;
    this.gates.forEach((g, i) => { g.st = 0; g.k = 1; g.s = g.s % L; }); this.items.forEach(o => { o.st = 0; o.s %= L; o.p.copy(o.b); }); this.pows.forEach(o => { o.st = 0; o.s %= L; o.m.visible = true; }); this.targets.forEach(o => { o.st = 0; o.b ? o.p.copy(o.b) : (o.b = o.p.clone()); }); this.haz = this.haz.filter(o => !o.tmp); this.haz.forEach(o => { o.st = 0; o.s %= L; }); for (let i = 0; i < this.hm.instanceMatrix.count; i++) this.hm.setMatrixAt(i, HIDE); this.eggs.forEach(e => (e.on = 0));
    if (this.gold) { this.gold.st = 0; this.gold.m.visible = true; } if (this.crow) Object.assign(this.crow, { s: 70, hp: D.goal, inv: 0, tired: 0, v: 30, lob: 6, sh: this.crow.boss ? 4 : 0 }); if (this.rival) Object.assign(this.rival, { s: 14, v: 30, stun: 0, bump: 0 }); this.boosts.forEach(o => { o.s %= L; o.cd = 0; });
    this.nestP.copy(Cc.at(L, a)); this.nest.visible = !D.closed; this.nest.position.copy(this.nestP); this.rib.forEach(r => r.clear()); this.camDir.copy(t); this.camRoll = 0; this.camPos = null; this.state = 'ready'; this.stateT = 0; this.gfx.post.uniforms.uGray.value = 0; for (let i = 0; i < this.items.length; i++) { const o = this.items[i]; if (o.hue != null) { o.col = o.hue; o.hue = null; } if (o.loot) { o.s = o.loot % L; o.loot = 0; } setC(this.im, i, this.L.tints[o.col]); } if (this.im.instanceColor) this.im.instanceColor.needsUpdate = true; this.resetIdeas(); this.setGates(); this.resetMore(); this.setBeams();
  }
  setGates() { this.gates.forEach((g, i) => { if (g.st === 1) return this.gm.setMatrixAt(i, HIDE); M.makeBasis(a.copy(g.right).negate().multiplyScalar(g.rx * g.k * g.pk / 10), b.copy(g.up).multiplyScalar(g.ry * g.k * g.pk / 10), g.t); M.setPosition(g.pos); this.gm.setMatrixAt(i, M); setC(this.gm, i, g.st === 2 ? 0x777788 : i === this.next ? 0xffd23b : g.vir ? 0xff6fae : 0xbfe8ff); }); this.gm.instanceMatrix.needsUpdate = true; if (this.gm.instanceColor) this.gm.instanceColor.needsUpdate = true; }
  setBeams() { let i = 0; const h = this.def.kind === 'eggs' ? 38 : 60; for (const o of this.targets) this.beams.setMatrixAt(i++, o.st ? HIDE : M.compose(o.p, Q.identity(), S.set(2.4, h, 2.4))); this.beams.setMatrixAt(i++, this.goalOpen && this.nest.visible ? M.compose(this.nestP, Q.identity(), S.set(7, 150, 7)) : HIDE); this.beams.setMatrixAt(i++, this.gold && !this.gold.st ? M.compose(this.gold.p, Q.identity(), S.set(1.2, 26, 1.2)) : HIDE); this.beams.instanceMatrix.needsUpdate = true; }
  get goalOpen() { const k = this.def.kind; return k === 'race' || k === 'duel' ? this.s > this.world.course.len - 90 : k === 'endless' || k === 'school' || k === 'demo' ? false : this.portals ? this.portalOn : this.goalN >= this.def.goal; }
  get mult() { return (Math.min(10, 1 + Math.floor(this.combo / 6)) + (this.baseM || 0)) * (this.f.rush > 0 ? 2 : 1) * (this.double > 0 ? 2 : 1); }

  // ------------------------------------------------------------------ scoring
  add(n, p, cls, txt) { const v = Math.round(n * this.mult * (this.skyK || 1) * (1 + (this.bo.score || 0) * 0.25 + (this.bud?.id === 'echo' ? 0.02 + this.bud.lv * 0.02 : 0))); this.score += v; if (p) this.ui.pop(txt ? `${txt} +${v}` : `+${v}`, p, cls); }
  chain(n = 1) { const m = this.mult; this.combo += n; this.comboT = 4.2; this.maxCombo = Math.max(this.maxCombo, this.combo); const q = this.mult; if (this.f.rush <= 0 && (m < 5 && q >= 5 || m < 10 && q >= 10)) this.ui.feed?.(`x${q} combo`, 'near'); }
  charge(v) { if (this.f.rush > 0) return; const o = this.meter; this.meter = Math.min(1, this.meter + v * (1 + (this.bo.rush || 0) * 0.5)); if (o < 1 && this.meter >= 1) { (this.save.d.stats.rushes || 0) > 2 ? this.ui.feed?.('Rush ready', 'good') : this.ui.banner('Cluck Rush ready!', 'rush'); this.au.power(); } }
  startRush() { if (this.meter < 1 || this.state !== 'play') return; this.meter = 0; this.f.rush = 3.6 + this.save.d.up.rush * 0.45 + this.save.perk('rush') * 0.9; if (this.crow?.sh > 0) this.crack(4); this.au.rush(); this.ui.buzz(60); this.white = 0.5; this.ui.banner('CLUCK RUSH!', 'rush'); this.shake = 0.5; this.rushes = (this.rushes || 0) + 1; }
  pick(o, i) {
    o.st = 2; this.im.setMatrixAt(i, HIDE); this.got++; if (this.order) { if (this.need(o.col)) { this.gotOrder[o.col]++; this.goal1(); } } else if (this.def.kind === 'harvest') this.goal1(); if (this.golden) { this.bonus++; this.add(20); } this.chain(); this.add(10); this.charge(0.012); this.f.energy = Math.min(1, this.f.energy + 0.035); this.au.collect(this.combo % 16); this.ui.buzz(8);
    this.gfx.fx.burst(o.p, 6, 9, 0.5, 0.5, [this.L.tints[o.col], 0xffffff], 0, this.f.vel);
    // the match-3 twist: three of a colour in a row
    if (this.slots.length && this.slots[0] !== o.col) { this.slots = [o.col]; this.trioChain = 0; } else this.slots.push(o.col);
    if (this.slots.length >= 3) { this.slots = []; this.trios++; this.trioChain++; const k = this.trioChain; this.au.trio(k); this.ui.buzz(35); this.style('trio', 2); this.crack(2); this.add(100 * Math.min(k, 4) * (1 + this.save.perk('trio') * 0.3), this.f.pos, 'trio', k > 1 ? `Trio chain x${k}` : 'Trio!'); this.charge(0.13 + k * 0.03); this.f.boost = Math.max(this.f.boost, 0.35); this.gfx.fx.burst(this.f.pos, 22, 20, 0.55, 0.8, [this.L.tints[o.col], 0xffffff, 0xffd23b], 0, this.f.vel); this.trioCol = o.col; if (!this.calm) this.time += (this.bo.trio || 0) + (this.bud?.id === 'tock' ? 0.4 + this.bud.lv * 0.25 : 0); for (const q of this.items) if (!q.st && q.col === o.col && q.p.distanceToSquared(this.f.pos) < 42 * 42) q.st = 1; this.ev.push('trio'); }
  }
  /** Air show points. The same trick twice in a row earns nothing. */
  style(kind, n) { if (this.def.kind !== 'stunt' || this.goalN >= this.def.goal) return; if (this.last === kind) { this.ui.pop('Mix it up!', this.f.pos, 'bad'); return; } this.last = kind; this.ui.pop(`+${n} style`, this.f.pos, 'time'); this.goalN = Math.min(this.def.goal - 1, this.goalN + n - 1); this.goal1(); }
  /** Chip at a boss shield. */
  crack(n) { const k = this.crow; if (!k?.boss || k.sh <= 0 || k.hp <= 0 || k.inv > 0) return; k.sh = Math.max(0, k.sh - n); this.shake = Math.max(this.shake, 0.4); this.gfx.fx.burst(k.p, 14, 16, 0.8, 0.8, [0x6fe8ff, 0xffffff], 4); if (k.sh) this.ui.pop('Shield cracked', this.f.pos, 'time'); else { k.tired = 0; this.au.boom(); this.ui.banner('Shield down! Ram it!', 'goal'); } }
  goal1() { this.goalN++; if (this.goalN === this.def.goal && !this.crow) { if (this.def.closed && this.def.kind !== 'demo') this.placeNest(); const left = !this.def.closed && this.world.course.len - this.s > 260; this.ui.banner(left ? 'Golden hour!' : 'Goal done! Head home', 'goal'); if (left) { this.paintGold(); this.ui.hint('Every treat is now a coin', 4); } this.au.power(); this.setBeams(); } }
  hit(kind, n) {
    if (this.inv > 0 || this.f.rush > 0 || this.done) return false; this.lastHit = n || kind; this.inv = 1.7; this.shake = 1; this.ui.buzz(120); this.au.hit(); this.gfx.fx.burst(this.f.pos, 26, 13, 0.6, 1.2, [0xffffff, 0xf4ead0, 0xe8dcc0], 5, this.f.vel);
    if (this.shield > 0) { this.shield = 0; this.ui.pop('Shield saved you', this.f.pos, 'good'); return true; }
    if (this.bud?.id === 'shelly' && this.bud.cd <= 0 && !this.calm) { this.bud.cd = 75 - this.bud.lv * 9; this.bud.happy = 1; this.ui.pop('Shelly took it!', this.f.pos, 'good'); this.gfx.fx.burst(this.bud.p, 18, 12, 0.6, 0.8, [0x7bd68a, 0x8a5a2b], 5, this.f.vel); return true; }
    if (this.calm) { if (this.def.kind === 'school') { this.time -= 3; this.crashes++; } this.hurt = 0.6; this.combo = 0; this.ui.pop(kind, this.f.pos, 'bad'); return true; }
    this.hp--; this.crashes++; this.combo = 0; this.trioChain = 0; this.slots = []; this.hurt = 1; this.nearO = null; this.ui.pop(kind, this.f.pos, 'bad'); if (this.hp <= 0) { if (this.wind2 || this.bot || this.def.twist?.hp) this.end(false, 'Out of feathers'); else { this.wind2 = true; this.state = 'mash'; this.mash = { n: 0, t: 3.6, hold: 0 }; this.inp.fn = 0; this.f.trick = null; this.f.trickAng = 0; this.f.rush = 0; this.ui.banner('Flap! Flap! Flap!', 'mash'); } } return true;
  }

  // ------------------------------------------------------------------ simulation
  step(dt) {
    const f = this.f, W = this.world, Cc = W.course, D = this.def, I = this.inp; this.clock += dt; this.stateT += dt; this.stepBuddy(dt);
    if (this.state === 'ready') { W.t = this.clock; f.step(dt, { x: 0, y: 0, tuck: false }, this.env); if (this.stateT > 1.5) { this.state = 'play'; this.au.cluck(); } else return; }
    if (this.state === 'won') { this.endT += dt; if (this.party) this.stepParty(dt); f.prev.copy(f.pos); f.pos.lerp(a.copy(this.nestP).setY(this.nestP.y - 0.4), damp(5, dt)); f.fwd.lerp(b.copy(f.fwd).setY(0).normalize(), damp(4, dt)).normalize(); f.phi *= 1 - damp(6, dt); f.orient(UP); f.flapT -= dt; if (this.endT < 0.9 && f.flapT < -0.05) f.flapT = 0.26; return; }
    if (this.state === 'lost') { this.endT += dt; f.vel.y -= 18 * dt; f.vel.multiplyScalar(1 - 0.5 * dt); f.pos.addScaledVector(f.vel, dt); const g = W.ground(f.pos.x, f.pos.z) + 1; if (f.pos.y < g) { f.pos.y = g; f.vel.y = Math.abs(f.vel.y) * 0.4; f.vel.x *= 0.7; f.vel.z *= 0.7; } this.spinL = (this.spinL || 0) + dt * 7; return; }
    if (this.state === 'mash') return this.stepMash(dt);
    if (this.state !== 'play') return;
    this.t += dt; W.t = this.clock; this.inv -= dt; this.magnet -= dt; this.shield -= dt; this.double -= dt; if ((this.wind -= dt) > 0) f.energy = 1; if (D.kind === 'race' && (this.recT -= dt) <= 0) { this.recT += 0.25; this.rec?.push(Math.round(f.pos.x), Math.round(f.pos.y), Math.round(f.pos.z)); } this.eggCd -= dt; this.hurt = Math.max(0, this.hurt - dt * 1.6);
    if (I.flap && f.flap()) { this.au.flap(); this.flapsAll = (this.flapsAll || 0) + 1; this.gfx.fx.burst(a.copy(f.pos).addScaledVector(f.fwd, -1), 2, 3, 0.35, 0.8, [0xffffff, 0xf0e4c8], 2, f.vel); }
    if (I.tap && !I.tuck && !this.wasTuck) { const k = f.startTrick(I.x, I.y); if (k) { this.au.trick(); this.inv = Math.max(this.inv, k === 'loop' ? 0.2 : 0.45); } } I.tap = false; /* a tap shorter than one frame still counts */
    if (I.tuck) { if (!this.wasTuck) this.tuckT = 0; this.tuckT += dt; } else if (this.wasTuck && this.tuckT < 0.24) { const k = f.startTrick(I.x, I.y); if (k) { this.au.trick(); this.ui.buzz(25); this.inv = Math.max(this.inv, k === 'loop' ? 0.2 : 0.45); } } this.wasTuck = I.tuck;
    this.assist(dt); f.step(dt, I, this.env);
    if (f.done) { let k = f.done; f.done = null; if (k === 'roll') { const again = this.clock - this.rollAt < 1.5 && this.rollN === f.rollDir; this.rollAt = again ? -9 : this.clock; this.rollN = f.rollDir; if (again) k = 'corkscrew'; } this.chain(2); this.charge(0.05); this.style(k, { loop: 3, corkscrew: 3, tumble: 2 }[k] || 1); if (k === 'loop') { this.loops++; this.add(120, f.pos, 'good', 'Loop!'); f.boost = 0.6; } else if (k === 'tumble') { this.tumbles++; this.add(70, f.pos, 'good', 'Tumble!'); f.boost = Math.max(f.boost, 0.4); } else if (k === 'corkscrew') { this.corks++; this.rolls++; this.add(130, f.pos, 'perfect', 'Corkscrew!'); f.boost = Math.max(f.boost, 0.5); } else { this.rolls++; this.add(50, f.pos, 'good', 'Barrel roll!'); } }
    if ((this.comboT -= dt) < 0 && this.combo > 0) { this.combo = 0; this.trioChain = 0; }
    // progress along the course
    const n = Cc.near(f.pos, this.s, 50); if (n.d >= 95 && (D.kind === 'race' || D.kind === 'duel')) this.s = Cc.near(f.pos, this.s, 250).s; /* no short cuts in a race */ else if (n.d < 95 || !D.closed) this.s = n.d < 160 ? n.s : Cc.near(f.pos, Cc.len / 2, Cc.len / 2).s; else { const m = Cc.near(f.pos, this.s, 700); this.s = m.s; }
    this.stepMore(dt); if (this.state !== 'play') return; this.stepIdeas(dt); if (this.state !== 'play') return;
    this.collide(dt); if (this.state !== 'play') return;
    this.stepGates(); this.stepItems(dt); this.stepHaz(dt); this.stepAir(dt); this.stepGoals(dt); if (this.state !== 'play') return;
    // edge of the world
    const R0 = Math.hypot(f.pos.x, f.pos.z); if (R0 > 860) { const k = (R0 - 860) * 0.35 * dt / R0; f.vel.x -= f.pos.x * k; f.vel.z -= f.pos.z * k; this.ui.hint('Strong headwind: turn back!', 1); } if (f.pos.y > 250) f.vel.y -= (f.pos.y - 250) * 0.6 * dt;
    if (f.stall > 0.5) this.ui.hint('Stalling! Flap or dive', 0.6);
    if (!this.untimed) this.time -= dt; if (this.time < this.beepAt && this.time > 0) { this.beepAt--; this.au.beep(this.beepAt < 1); this.ui.buzz(20); } if (this.time > 6) this.beepAt = 5;
    if (this.time <= 0) { this.time = 0; if (D.kind === 'school' && this.goalN) { this.nestHere(); this.end(true); } else this.end(D.kind === 'endless', D.kind === 'endless' ? '' : 'Out of time'); }
    if (D.i === 0 && !this.bot) this.tutor();
  }
  /** Second wind: once a flight, six quick flaps bring a beaten chicken back. */
  stepMash(dt) {
    const f = this.f, m = this.mash, I = this.inp, g = this.world.ground(f.pos.x, f.pos.z) + 1.4; f.prev.copy(f.pos); m.t -= dt; f.flapT -= dt; this.hurt = Math.max(0.25, this.hurt - dt); f.vel.y = Math.max(-9, f.vel.y - 9 * dt); f.vel.x *= 1 - dt * 1.2; f.vel.z *= 1 - dt * 1.2; f.pos.addScaledVector(f.vel, dt); if (f.pos.y < g) { f.pos.y = g; f.vel.y = 4; }
    f.fwd.lerp(b.copy(f.fwd).setY(0).normalize(), damp(6, dt)).normalize(); f.phi *= 1 - damp(5, dt); f.orient(UP); let k = I.fn || 0; I.fn = 0; if (I.flap && (m.hold += dt) > 0.32) { m.hold = 0; k++; } else if (!I.flap) m.hold = 0;
    for (; k > 0 && m.n < 6; k--) { m.n++; f.vel.y = Math.min(8, f.vel.y + 5); f.flapT = 0.26; this.au.flap(); this.au.collect(m.n * 2); this.ui.buzz(20); this.gfx.fx.burst(f.pos, 6, 8, 0.5, 0.7, [0xffffff, 0xffd23b], 4); } this.ui.hint(`${m.n} of 6 flaps`, 0.4);
    if (m.n >= 6) { this.state = 'play'; this.hp = 1; this.inv = 3; f.energy = 1; f.vel.copy(f.fwd).setY(0).normalize().multiplyScalar(26).setY(11); f.boost = 0.8; this.slow = 0.4; this.white = 0.4; this.au.rush(); this.ui.buzz(90); this.ui.banner('Second wind!', 'goal'); this.gfx.fx.burst(f.pos, 40, 20, 0.7, 1, CONF, 0, f.vel); } else if (m.t <= 0) this.end(false, 'Out of feathers');
  }
  takeFeather(id) { const B = this.bo; B[id] = (B[id] || 0) + 1; this.inv = Math.max(this.inv, 1.5); if (id === 'heart') { this.maxHp++; this.hp = this.maxHp; } if (id === 'wide') { for (const g of this.gates) { g.rx *= 1.125; g.ry *= 1.125; } this.setGates(); } if (id === 'lungs') this.f.up2.lungs += 3; if (id === 'shield') this.shield = 30; if (id === 'calm') this.haz.filter(o => !o.off).forEach((o, i) => { if (i % 3 === 0) o.off = 1; }); this.gfx.fx.burst(this.f.pos, 24, 16, 0.6, 0.9, [FEATHERS.find(q => q.id === id).c, 0xffffff], 0, this.f.vel); }
  /** The buddy: keeps formation, and leaves it to do its job. */
  stepBuddy(dt) {
    const k = this.bud, f = this.f, lv = k.lv; if (!k) return; k.cd -= dt; k.happy = Math.max(0, k.happy - dt); const T = this.clock;
    if (this.state === 'play') {
      if (k.id === 'puff' && f.energy < 0.45) f.energy += dt * (0.03 + lv * 0.015); if (k.id === 'sparky') this.charge(dt * (0.005 + lv * 0.003)); if (k.id === 'dot' && k.cd <= 0) { k.cd = 6; if (this.hp < this.maxHp && this.t > 10) { this.hp++; k.cd = 60 - lv * 7; k.happy = 1; this.ui.pop('Dot mended a heart', f.pos, 'good'); this.au.power(); } }
      if (k.id === 'peep' && k.cd <= 0 && !k.job) { k.cd = 0.4; let m = 48, r = null; for (const o of this.items) if (!o.st) { const q = o.p.distanceTo(f.pos); if (q < m && a.copy(o.p).sub(f.pos).dot(f.fwd) > 4 && q > 7) { m = q; r = o; } } if (r) k.job = { o: r, t: 1.6 }; }
      if (k.id === 'flint' && k.cd <= 0 && !k.job && this.haz.length) { k.cd = 0.4; const r = this.haz.find(o => !o.st && !o.off && o.mode !== 'bolt' && o.p.distanceTo(f.pos) < 55 && a.copy(o.p).sub(f.pos).dot(f.fwd) > 6); if (r) k.job = { o: r, t: 1.6, burn: 1 }; }
    }
    if (k.job && ((k.job.t -= dt) < 0 || k.job.o.st)) { k.job = null; k.cd = Math.max(k.cd, 1); }
    if (k.job) { a.copy(k.job.o.p).sub(k.p); const l = a.length(); k.p.addScaledVector(a.divideScalar(l || 1), Math.min(l, (f.V + 34) * dt)); k.dir = Math.atan2(a.x, a.z); if (l < 2) { const o = k.job.o; k.happy = 0.8; if (k.job.burn) { o.st = 1; this.add(100, o.p, 'good', 'Flint!'); this.au.boom(); this.gfx.fx.burst(o.p, 18, 15, 0.8, 0.7, [0xff6a1f, 0xffc83d], 3); k.cd = 15 - lv * 2; } else { o.st = 1; this.au.peep(); k.cd = 5 - lv * 0.7; } k.job = null; } return; }
    k.p.addScaledVector(f.vel, dt); a.copy(f.pos).addScaledVector(f.right, 2.9 + Math.sin(T * 0.7) * 0.6).addScaledVector(f.fwd, -1.6 + Math.sin(T * 0.9) * 0.7); a.y += 0.9 + Math.sin(T * 2.3) * 0.35; if (this.state === 'won') a.copy(this.nestP).add(b.set(Math.cos(T * 2.4) * 4, 2.5, Math.sin(T * 2.4) * 4)); k.p.lerp(a, damp(5.5, dt)); if (k.p.distanceToSquared(f.pos) > 60 * 60) k.p.copy(a); k.dir = Math.atan2(f.fwd.x, f.fwd.z);
  }
  /** Gentle pull towards the centre of the next gate when already lined up. */
  assist(dt) { if (this.save.d.set.assist === false || this.bot) return; const g = this.gates[this.next]; if (!g || g.st) return; a.copy(g.pos).sub(this.f.pos); const l = a.length(); if (l > 75 || l < 6) return; a.divideScalar(l); if (a.dot(b.copy(this.f.vel).normalize()) < 0.93) return; a.addScaledVector(b, -a.dot(b)); this.f.vel.addScaledVector(a, dt * 15); }
  collide(dt) {
    const f = this.f, W = this.world, g = W.ground(f.pos.x, f.pos.z), sea = W.isSea(f.pos.x, f.pos.z), alt = f.pos.y - g;
    if (alt < 0.9) {
      const wall = -alt + 0.9 > 3.2, sp = f.V;
      if (wall) { a.set(0, 0, 0); for (let k = 0; k < 8; k++) { const q = k / 8 * TAU, x = Math.cos(q), z = Math.sin(q), h = Math.max(W.h(f.pos.x + x * 7, f.pos.z + z * 7), W.h(f.pos.x + x * 13, f.pos.z + z * 13)); if (h < g) { a.x += x * (g - h); a.z += z * (g - h); } } if (a.lengthSq() < 0.01) a.copy(f.vel).negate(); a.y = 0; a.normalize(); this.hit('Bonk!', this.L.id); b.copy(f.vel).setY(0); const dn = b.dot(a); if (dn < 0) b.addScaledVector(a, -1.5 * dn); if (b.length() < 16) b.addScaledVector(a, 8).setLength(18); f.vel.set(b.x, 13, b.z); f.pos.addScaledVector(a, 1.5); f.pos.y = Math.max(f.pos.y, Math.min(g + 1.4, f.pos.y + 6)); f.trick = null; f.trickAng = 0; f.phi *= 0.3; }
      else { const vy = f.vel.y; f.pos.y = g + 0.9; if (vy < -13 && !(sea && vy > -20)) this.hit(sea ? 'Belly flop!' : 'Hard landing!'); f.vel.y = Math.max(3.5, -vy * 0.45); if (f.trick?.kind === 'loop') { f.trick = null; } if (vy < -3) this.squash = Math.min(0.5, -vy * 0.035); if (vy < -4) { sea ? this.au.splash() : this.au.near(); this.shake = Math.max(this.shake, 0.3); } this.gfx.fx.burst(a.copy(f.pos).setY(g), 8, 7, 0.5, 0.6, sea ? [this.L.sea[2], this.L.sea[1]] : [this.L.side, 0xe8dcc0], 14, f.vel); }
    } else if (alt < 5 && f.V > 21) { this.skimT += dt; this.skimAll += dt; f.energy = Math.min(1, f.energy + dt * 0.2); if ((this.skimTick = (this.skimTick || 0) + dt) > 0.3) { this.skimTick = 0; this.comboT = Math.max(this.comboT, 2); this.add(8, this.skimT > 0.6 ? f.pos : null, 'skim', 'Skim'); this.charge(0.012); } if (Math.random() < dt * 40) this.gfx.fx.add(f.pos.x, g + 0.2, f.pos.z, (Math.random() - 0.5) * 8, 4 + Math.random() * 5, (Math.random() - 0.5) * 8, 0.6, 0.6, sea ? this.L.sea[2] : this.L.side, 14, 0.5); if (sea && this.skimT > 0.3 && Math.random() < dt * 3) this.au.splash(); } else this.skimT = 0;
    const s = W.scenery(f.pos, 0.85, 4);
    if (s && s.d <= 0) { if (this.nearCd.get(s.o) > this.t) { /* already bounced */ } else { this.nearCd.set(s.o, this.t + 1.2); if (this.hit('Ouch!', s.o.id)) { a.set(f.pos.x - s.o.x, 0, f.pos.z - s.o.z).normalize(); f.vel.multiplyScalar(0.55).addScaledVector(a, 9); f.vel.y = Math.max(f.vel.y, 8); f.trick = null; f.trickAng = 0; } } this.nearO = null; }
    else if (s && s.d < 3.4) { if (!(this.nearCd.get(s.o) > this.t)) this.nearO = s.o; } else if (this.nearO) { const o = this.nearO; this.nearO = null; this.nearCd.set(o, this.t + 5); if (f.V > 22 && this.inv <= 0.5) this.nearMiss(); }
  }
  /** Thermals lift and refill; boost rings throw you forward; a rival races you home. */
  stepAir(dt) {
    const f = this.f, D = this.def, len = this.world.course.len; for (const o of this.therms) { const h = Math.hypot(f.pos.x - o.p.x, f.pos.z - o.p.z); if (h > 13 || f.pos.y > o.p.y + 95) continue; f.vel.y += 21 * dt * smooth(13, 6, h); f.energy = Math.min(1, f.energy + dt * 0.5); this.thermT += dt; this.charge(dt * 0.03); if (!o.on || this.t - o.on > 4) this.ui.pop('Thermal!', f.pos, 'time'); o.on = this.t; if (Math.random() < dt * 30) this.gfx.fx.add(f.pos.x + (Math.random() - 0.5) * 8, f.pos.y - 4, f.pos.z + (Math.random() - 0.5) * 8, f.vel.x * 0.6, 20, f.vel.z * 0.6, 0.6, 0.8, 0xbff4ff, 0, 0.4); }
    for (const o of this.boosts) { if (D.closed && this.s > o.s + 90) o.s += len; if ((o.cd -= dt) > 0 || o.p.distanceToSquared(f.pos) > 56) continue; o.cd = 4; f.boost = Math.max(f.boost, 1.2); f.vel.addScaledVector(o.t, 5); this.chain(1); this.add(40, f.pos, 'good', 'Boost!'); this.au.trick(); this.ui.buzz(30); this.gfx.fx.burst(o.p, 16, 14, 0.6, 0.6, [0x5ff0a0, 0xffffff], 0, f.vel); }
    const k = this.rival; if (!k || this.done) return; const Cc = this.world.course, gap = k.s - this.s, base = lerp(26, 31.5, D.t) * (this.t < 3 ? 0.9 : 1), v = (k.stun -= dt) > 0 ? 13 : base + clamp(-gap / 18, -5, 9); k.v += (v - k.v) * damp(2.5, dt); k.s += k.v * dt; k.bump -= dt;
    Cc.off(k.s, Math.sin(this.clock * 0.8) * 6 + 3, Math.sin(this.clock * 1.3) * 2.5, k.p); if (k.bump <= 0 && k.p.distanceToSquared(f.pos) < 14) { k.bump = 3; k.stun = 1.7; this.add(120, k.p, 'good', 'Bumped!'); this.au.squawk(); this.shake = 0.5; this.ui.buzz(50); f.boost = Math.max(f.boost, 0.7); this.gfx.fx.burst(k.p, 16, 14, 0.6, 0.9, [0x7a2f3a, 0x2fa8a0], 5, f.vel); }
    const lead = gap < 0; if (this.lead !== lead && this.t > 4) { if (this.t - (this.leadT || 0) > 3) { this.leadT = this.t; this.ui.pop(lead ? 'You lead!' : 'He got past!', f.pos, lead ? 'good' : 'bad'); } } this.lead = lead; if (k.s >= len - 2) this.end(false, 'The rooster got home first');
  }
  nearMiss() { this.nears++; this.style('near', 2); this.chain(1); this.add(40, this.f.pos, 'near', 'Near miss'); this.charge(0.05); this.f.energy = Math.min(1, this.f.energy + 0.15); this.au.near(); this.ui.buzz(18); }
  stepGates() {
    const f = this.f, D = this.def, len = this.world.course.len; let ch = false;
    for (let i = 0; i < this.gates.length; i++) {
      const g = this.gates[i]; if (g.st === 1 && !D.closed) continue;
      if (D.closed && this.s > g.s + 80) { g.s += len; g.st = 0; g.k = Math.max(0.62, g.k * (D.kind === 'endless' ? 0.93 : 1)); ch = true; continue; } if (g.st === 1) continue;
      const q = a.copy(f.pos).sub(g.pos).dot(g.t); if (Math.abs(q) > 12) { if (g.st === 0 && this.s > g.s + 14 && this.s < g.s + 60 && i >= this.next) { g.st = 2; ch = true; if (D.kind === 'race' || D.kind === 'endless') { this.ui.pop('Gate missed', f.pos, 'bad'); this.combo = 0; this.trioChain = 0; this.au.no(); } } continue; }
      const p = b.copy(f.prev).sub(g.pos).dot(g.t); if (!((p < 0 && q >= 0) || (p > 0 && q <= 0 && g.st === 2))) continue;
      a.lerpVectors(f.prev, f.pos, p / (p - q)).sub(g.pos); const x = a.dot(g.right) / (g.rx * g.k * g.pk + 0.8), y = a.dot(g.up) / (g.ry * g.k * g.pk + 0.8), r = Math.hypot(x, y); if (r > 1.02) { if (r < 1.3 && !g.st) this.ui.pop('So close!', f.pos, 'bad'); continue; }
      g.st = 1; ch = true; this.gatesHit++; const perf = g.vir ? Math.abs(f.phi - g.roll) < 0.48 : r < 0.42; this.chain(perf ? 3 : 2); f.boost = Math.max(f.boost, 0.55); f.energy = Math.min(1, f.energy + 0.22); this.charge(perf ? 0.1 : 0.05); this.au.gate(perf); this.ui.buzz(perf ? 40 : 20);
      this.crack(1); this.style(perf && g.vir ? 'virage' : perf ? 'bullseye' : 'gate', perf && g.vir ? 3 : perf ? 2 : 1); if (perf && g.vir) { this.virages++; this.add(150, f.pos, 'perfect', 'Perfect virage!'); } else this.add(perf ? 80 : 50, f.pos, perf ? 'perfect' : 'good', perf ? 'Bullseye!' : 'Gate');
      if (D.kind === 'race' || D.kind === 'endless') { const nx = this.gates[(i + 1) % this.gates.length], gap = Math.max(60, ((nx.s - g.s) % len + len) % len), v = D.kind === 'race' ? lerp(23.5, 26.5, D.t) : Math.min(41, 23 + this.gatesHit * 0.24), add = gap / v * (this.helped ? 1.25 : 1) + (perf ? 0.6 : 0) + (this.bo.time || 0) * 0.5; this.time = Math.min(this.time + add, 45); this.ui.pop(`+${add.toFixed(1)}s`, f.pos, 'time'); }
      if (D.kind === 'endless' && this.gatesHit % 8 === 0) { if (this.bo.shield) this.shield = 30; const L3 = [...FEATHERS].sort(() => Math.random() - 0.5).slice(0, 3); this.bot ? this.takeFeather(L3[0].id) : this.ui.offer?.(L3); }
      for (let k = 0; k < 20; k++) { const u = k / 20 * TAU; a.copy(g.pos).addScaledVector(g.right, Math.cos(u) * g.rx * g.k).addScaledVector(g.up, Math.sin(u) * g.ry * g.k); b.copy(a).sub(g.pos).multiplyScalar(1.6).addScaledVector(f.vel, 0.6); this.gfx.fx.add(a.x, a.y, a.z, b.x, b.y, b.z, 0.9, 0.7, perf ? CONF[k % 5] : 0xffd23b, 0, 1); }
    }
    let nx = -1, bs = 1e9; this.gates.forEach((g, i) => { if (!g.st && g.s > this.s - 8 && g.s < bs) { bs = g.s; nx = i; } }); if (nx !== this.next) { this.next = nx; ch = true; } if (ch) this.setGates();
  }
  stepItems(dt) {
    const f = this.f, mr = (f.rush > 0 ? 24 : this.magnet > 0 ? 26 : 5.2 + (this.save.d.up.magnet + this.save.perk('magnet') * 1.5) * 1.3 + (this.bo.magnet || 0) * 6), len = this.world.course.len, cl = this.def.closed;
    for (let i = 0; i < this.items.length; i++) {
      const o = this.items[i]; if (cl && this.s > o.s + 90) { if (o.loot) { o.s = o.loot; o.loot = 0; while (o.s < this.s) o.s += len; } else o.s += len; if (o.hue != null) { o.col = o.hue; o.hue = null; setC(this.im, i, this.golden ? 0xffd23b : this.L.tints[o.col]); this.im.instanceColor.needsUpdate = true; } o.st = 0; o.p.copy(o.b); }
      if (o.st === 2) continue; const q = o.p.distanceToSquared(f.pos);
      if (o.st === 1) { a.copy(f.pos).sub(o.p); const l = a.length(); o.p.addScaledVector(a.divideScalar(l || 1), Math.min(l, (f.V + 38) * dt)); if (l < 2.6) this.pick(o, i); } else if (q < 9) this.pick(o, i); else if (q < mr * mr) o.st = 1;
    }
    for (const o of this.pows) { if (cl && this.s > o.s + 90) { o.s += len; o.st = 0; o.m.visible = true; } if (!o.st && o.p.distanceToSquared(f.pos) < 26) { o.st = 1; o.m.visible = false; this.au.power(); this.ui.buzz(30); this.gfx.fx.burst(o.p, 18, 14, 0.7, 0.7, CONF, 0, f.vel); const k = o.k; if (k === 'magnet') this.magnet = 9; if (k === 'shield') this.shield = 25; if (k === 'clock') this.time += 8; if (k === 'chili') { f.boost = 2.4; } if (k === 'double') this.double = 12; if (k === 'feather') this.wind = 9; if (k === 'heart') { if (this.hp < this.maxHp) this.hp++; else this.add(200); } this.ui.pop({ magnet: 'Corn magnet!', shield: 'Egg-shell shield!', clock: '+8 seconds', chili: 'Hot sauce!', heart: 'Fluffed up!', double: 'Double points!', feather: 'Endless wings!' }[k], f.pos, 'good'); } }
    if (this.gold && !this.gold.st && this.gold.p.distanceToSquared(f.pos) < 40) { this.gold.st = 1; this.slow = 0.35; this.gold.m.visible = false; this.goldGot = true; this.add(500, f.pos, 'trio', 'Golden egg!'); this.au.trio(3); this.ui.buzz(80); this.gfx.fx.burst(this.gold.p, 36, 20, 0.9, 1.2, [0xffd23b, 0xfff0a0, 0xffffff], 0, f.vel); this.setBeams(); }
  }
  stepHaz(dt) {
    const f = this.f, len = this.world.course.len;
    this.haz.forEach((o, i) => {
      if (o.off) { this.hm.setMatrixAt(i, HIDE); return; }
      if (o.st) { if (this.def.closed && this.s > o.s + 60 && !o.tmp) { o.s += len; o.st = 0; } this.hm.setMatrixAt(i, HIDE); return; } if (this.def.closed && this.s > o.s + 120 && !o.tmp) o.s += len;
      o.prev.copy(o.p); const T = this.clock * o.w + o.ph;
      if (o.tmp) { o.life -= dt; o.p.y -= dt * 2; if (o.life < 0) o.st = 1; } else if (o.mode === 'orbit') o.p.set(o.b.x + Math.cos(T) * o.r, o.b.y + Math.sin(T * 2.1) * 2.5, o.b.z + Math.sin(T) * o.r); else if (o.mode === 'bolt') { this.stepBolt(o, i, T, dt); return; } else if (o.mode === 'bob') { a.crossVectors(o.t, UP).normalize(); o.p.copy(o.b).addScaledVector(a, Math.sin(T) * o.r * 0.8); o.p.y += Math.cos(T * 1.7) * 5; } else { const u = (Math.abs(T) * 0.32) % 1; o.p.copy(o.b); o.p.y = o.g + (o.b.y + 9 - o.g) * 4 * u * (1 - u); if (Math.random() < dt * 14 && o.p.distanceToSquared(f.pos) < 200 * 200) this.gfx.fx.add(o.p.x, o.p.y - 1, o.p.z, 0, -2, 0, 1.1, 0.6, this.hzCol, 0, 0); }
      const q = o.p.distanceTo(f.pos); b.copy(o.p).sub(o.prev); if (o.mode === 'orbit' && !o.tmp && b.lengthSq() > 1e-6) Q.setFromAxisAngle(UP, Math.atan2(b.x, b.z)); else Q.setFromAxisAngle(UP, this.clock * 1.5 + o.ph);
      this.hm.setMatrixAt(i, M.compose(o.p, Q, S.set(1.25, 1.25, 1.25)));
      if (q < 2.9) { if (f.rush > 0) { o.st = 1; this.add(150, o.p, 'good', 'Smash!'); this.au.boom(); this.shake = 0.6; this.gfx.fx.burst(o.p, 20, 18, 1, 0.8, [this.hzCol, 0xffffff], 6, f.vel); } else if (this.hit('Pecked!')) { f.vel.multiplyScalar(0.7); f.vel.y += 6; o.nr = 0; } } else if (q < 6.5) o.nr = 1; else if (o.nr) { o.nr = 0; if (this.inv <= 0.5) this.nearMiss(); }
    }); this.hm.instanceMatrix.needsUpdate = true;
  }
  /** Lightning: a spitting warning on the ground, then a strike from cloud to earth. */
  stepBolt(o, i, T, dt) {
    const f = this.f, u = (T * 0.36) % 1, on = u > 0.72 && u < 0.88, d = Math.hypot(o.b.x - f.pos.x, o.b.z - f.pos.z); o.p.copy(o.b); if (!on) { o.nr = u > 0.88 || u < 0.6 ? 0 : o.nr; o.hot = 0; o.p.y = -500; this.hm.setMatrixAt(i, HIDE); if (u > 0.3 && u < 0.72 && d < 260 && Math.random() < dt * 40) this.gfx.fx.add(o.b.x + (Math.random() - 0.5) * 3, o.b.y + (Math.random() - 0.5) * 36, o.b.z + (Math.random() - 0.5) * 3, 0, 6, 0, 0.9, 0.35, u > 0.55 ? 0xffffff : 0xffe14a, 0, 0); return; }
    if (!o.hot) { o.hot = 1; if (d < 130) { this.au.boom(); this.white = Math.max(this.white, 0.18 * smooth(130, 20, d)); } } this.hm.setMatrixAt(i, M.compose(o.b, Q.setFromAxisAngle(UP, Math.floor(this.clock * 20) * 1.7), S.set(1.25, 1.5, 1.25))); if (d < 3 && Math.abs(f.pos.y - o.b.y) < 45) { if (this.hit('Zapped!')) { f.vel.multiplyScalar(0.75); o.nr = 0; } } else if (d < 9 && !o.nr) { o.nr = 1; if (this.inv <= 0.5) this.nearMiss(); }
  }
  dropEgg() {
    if (this.eggCd > 0 || this.state !== 'play') return; const e = this.eggs.find(q => !q.on); if (!e) return; this.eggCd = 0.3; this.dropped++; e.on = 1; e.p.copy(this.f.pos).addScaledVector(this.f.up, -1); e.v.copy(this.f.vel).multiplyScalar(0.92); e.v.y -= 5; this.au.egg(); this.ui.buzz(15); if (this.def.kind !== 'eggs') this.f.vel.y += 2.2;
  }
  stepGoals(dt) {
    const f = this.f, D = this.def, W = this.world, Cc0 = W.course;
    this.eggs.forEach((e, i) => {
      if (!e.on) { this.eggm.setMatrixAt(i, HIDE); return; } e.v.y -= GRAV * 1.35 * dt; e.p.addScaledVector(e.v, dt); this.eggm.setMatrixAt(i, M.compose(e.p, Q.setFromAxisAngle(S.set(1, 0, 0), this.clock * 6), S.set(1.6, 1.6, 1.6)));
      let boom = e.p.y <= W.h(e.p.x, e.p.z) + 0.3; if (D.kind === 'eggs') for (const o of this.targets) if (!o.st && Math.hypot(o.p.x - e.p.x, o.p.z - e.p.z) < (boom ? 9 : 4.5) + this.save.d.up.splat * 0.7 && e.p.y < o.p.y + 5) { o.st = 1; boom = true; const r = Math.hypot(o.p.x - e.p.x, o.p.z - e.p.z) < 3.4; this.chain(3); this.add(r ? 200 : 120, e.p, r ? 'perfect' : 'good', r ? 'Direct hit!' : 'Splat!'); this.charge(0.14); this.time += 1.5; this.goal1(); this.setBeams(); this.ui.buzz(50); this.gfx.fx.burst(o.p, 26, 18, 1.1, 1, [0xf07a28, 0xfff3e0, 0xffd23b], 12); break; }
      for (const o of this.haz) if (!o.st && o.p.distanceToSquared(e.p) < 22) { o.st = 1; boom = true; this.add(150, o.p, 'good', 'Egged!'); }
      if (!boom && this.walls.length && this.eggWall(e)) boom = true;
      if (boom) { e.on = 0; this.au.boom(); this.gfx.fx.burst(e.p, 16, 11, 0.9, 0.7, [0xffffff, 0xffd23b, 0xfff6da], 14); if (e.p.distanceTo(f.pos) < 60) this.shake = Math.max(this.shake, 0.25); }
    }); this.eggm.instanceMatrix.needsUpdate = true;
    if (D.kind === 'rescue') for (const o of this.targets) if (!o.st && o.p.distanceToSquared(f.pos) < 72) { o.st = 1; this.chain(3); this.add(150, o.p, 'good', 'Chick saved!'); this.charge(0.15); this.time += 3; this.au.peep(); this.ui.buzz(40); this.gfx.fx.burst(o.p, 16, 12, 0.6, 0.8, [0xffe14a, 0xffffff], 0, f.vel); this.goal1(); this.setBeams(); }
    if (this.crow) this.stepCrow(dt); else if (D.closed && D.goal && this.goalN >= D.goal && this.s > this.nestS + 35) this.placeNest();
    if (this.goalOpen && this.nest.visible && this.portals) this.beamOn = true; else if (this.goalOpen && this.nest.visible) { if (!this.beamOn) { this.beamOn = true; this.setBeams(); } a.copy(f.pos).sub(this.nestP); const h = Math.hypot(a.x, a.z); if (h < 12 && a.y > -8 && a.y < 20) { const p = h < 4.5 && Math.abs(a.y) < 7; this.landP = p; this.squash = 0.32; if (p) this.slow = 0.35; if (this.rival) this.leadBy = Cc0.len - this.rival.s; this.add(p ? 300 : 100, f.pos, 'perfect', p ? 'Perfect landing!' : 'Home!'); this.end(true); } } else this.beamOn = false;
  }
  stepCrow(dt) {
    const k = this.crow, f = this.f, Cc = this.world.course, dir0 = Cc.tan(k.s, this.tv0 ||= V()), T0 = this.clock; if (k.hp <= 0 && !this.done && this.s > this.nestS + 35) this.placeNest(); if (this.done || k.hp <= 0) return; k.inv -= dt; const gap = k.s - this.s, base = Math.max(19, 26 + this.def.t * 2.5 - Math.max(0, (k.tired += dt) - 7) * 0.7); // it tires until you land a hit
     let v = k.inv > 0 ? 50 : gap > 110 ? 17 : k.sh > 0 ? base + clamp((48 - gap) * 0.25, -8, 12) : gap > 60 ? base - 4 : base; if (k.boss) { k.ring.visible = k.sh > 0 && k.hp > 0; k.ring.position.copy(k.p); k.ring.rotation.set(0, Math.atan2(dir0.x, dir0.z), T0 * 1.5, 'YXZ'); k.ring.scale.setScalar(1.1 + k.sh * 0.25); if (k.sh > 0 && this.t > 5 && this.t < 9) this.ui.hint('Fly gates or match trios to crack the shield', 0.5); } k.v += (v - k.v) * damp(2.5, dt); const dirT = Cc.tan(k.s, this.tv ||= V()); k.s += k.v * dt; if (gap < -20) k.s = this.s + 40;
    const T = this.clock; Cc.off(k.s, Math.sin(T * 1.1) * 5, Math.sin(T * 1.7) * 3, k.p); k.m.position.copy(k.p); Cc.tan(k.s, a); k.m.rotation.set(Math.sin(T * 14) * 0.08, Math.atan2(a.x, a.z), -Math.cos(T * 1.1) * 0.4 + Cc.bankAt(k.s) * 0.6, 'YXZ');
    // close and lined up: a small homing pull, so a good approach connects
    a.copy(k.p).sub(f.pos); const l = a.length(); if (k.inv <= 0 && k.sh <= 0 && l < 34 && l > 1) { a.divideScalar(l); if (a.dot(b.copy(f.vel).normalize()) > 0.85) f.vel.addScaledVector(a.addScaledVector(b, -a.dot(b)), dt * 26); }
    if (k.inv > 0 && Math.random() < dt * 30) this.gfx.fx.add(k.p.x, k.p.y, k.p.z, 0, 0, 0, 0.8, 0.8, 0x4a3f73, 3, 0);
    if (this.def.t > 0.3 && k.inv < 0 && gap > 12 && gap < 80 && (k.lob -= dt) < 0) { k.lob = lerp(5.5, this.def.kind === 'chase' ? 4 : 2.6, Math.min(1, this.def.t)) * (k.boss ? 1.25 : 1); const fan = !k.boss ? [0] : this.def.t > 0.95 ? [-9, 0, 9] : [-6, 6]; for (const fo of fan) if (this.haz.filter(o => o.tmp && !o.st).length < 6) { let o = this.haz.find(q => q.tmp && q.st); if (!o && this.haz.length < this.hm.instanceMatrix.count) { o = { tmp: 1, p: V(), prev: V(), b: V(), t: dirT.clone(), ph: 0, w: 1, r: 1, s: 0 }; this.haz.push(o); } if (o) { o.st = 0; o.life = 7; o.p.copy(k.p).addScaledVector(a.crossVectors(dirT, UP).normalize(), fo); this.au.squawk(); } } }
    if (k.sh > 0) { if (k.inv <= 0 && k.p.distanceToSquared(f.pos) < 60 && !(this.clang > this.clock)) { this.clang = this.clock + 1.5; f.vel.multiplyScalar(0.7); this.au.no(); this.shake = 0.5; this.ui.pop('Shielded!', f.pos, 'bad'); } return; }
    if (k.inv <= 0 && k.p.distanceToSquared(f.pos) < (k.boss ? 80 : 50)) { k.hp--; if (k.boss) k.sh = 4; k.inv = 1.6; k.tired = 0; this.inv = Math.max(this.inv, 0.8); if (this.hp < this.maxHp) { this.hp++; this.ui.pop('+1 heart', f.pos, 'good'); } this.shake = 0.8; this.ui.buzz(90); this.au.boom(); this.au.squawk(); this.chain(5); this.add(400, k.p, 'perfect', 'Bonked!'); this.charge(0.2); this.gfx.fx.burst(k.p, 34, 17, 0.9, 1.1, [0x2c2740, 0x7f3dbb, 0xffd23b], 8, f.vel); this.goalN++; f.vel.multiplyScalar(0.92); this.spill(9);
      if (k.hp <= 0) { this.slow = 0.8; k.m.visible = false; this.ui.banner(`${k.boss ? 'Boss' : 'Thief'} defeated!${this.portals ? '' : ' Fly home'}`, 'goal'); this.placeNest(); this.time = Math.max(this.time, 25); this.setBeams(); } else this.ui.banner(k.boss ? `Shield is back! ${k.hp} to go` : `${k.hp} more hit${k.hp > 1 ? 's' : ''}!`, 'goal'); }
  }
  /** Loop courses have no end, so the nest appears ahead, and again if it is missed. */
  placeNest() { const Cc = this.world.course; let s = this.s + 220; for (let q = s; q < s + 120; q += 10) if (Math.abs(Cc.bankAt(q)) < 0.3) { s = q; break; } this.nestS = s; Cc.at(s, this.nestP); if (this.portals) this.placePortal(s); this.nest.position.copy(this.nestP); this.nest.visible = true; this.setBeams(); }
  end(win, why) {
    if (this.done) return; this.done = true; this.state = win ? 'won' : 'lost'; this.endT = 0; this.why = why; this.f.trick = null; this.f.trickAng = 0; this.f.rush = 0; this.marker.visible = false; this.spinL = 0;
    if (win && this.def.kind !== 'endless') { this.score += Math.round(this.time * 10) + this.hp * 100; if (this.def.kind !== 'school') this.startParty(); this.au.win(); this.gfx.fx.burst(a.copy(this.nestP).setY(this.nestP.y + 3), 80, 20, 0.6, 2.2, CONF, 9); this.ui.banner(PRAISE[Math.floor(Math.random() * PRAISE.length)], 'goal'); } else { this.state = 'lost'; this.au.lose(); }
    this.ui.end(win);
  }
  third() { const [k, n] = this.def.third || []; return { trio: this.trios >= n, virage: this.virages >= n, near: this.nears >= n, clean: this.crashes === 0, time: this.time / this.limit >= n, loops: this.loops >= n, lead: (this.leadBy || 0) >= n }[k]; }

  /** What the guide arrow should point at. */
  target() {
    const D = this.def; if (this.runner?.on === 1) return this.runner.p; if (this.goalOpen && this.nest.visible) return this.nestP; if (this.crow && this.crow.hp > 0 && this.crow.sh <= 0) return this.crow.p;
    const T = this.targets.filter(o => !o.st); if (T.length) { let r = null, m = 1e9; for (const o of T) { const q = o.s > this.s - 5 ? o.s - this.s : 5e3 + o.p.distanceTo(this.f.pos); if (q < m) { m = q; r = o; } } if (r) return r.p; }
    if (this.next >= 0 && this.gates[this.next]) return this.gates[this.next].pos; if (D.kind === 'harvest') { let r = null, m = 1e12; for (const o of this.items) if (o.st < 2 && this.need(o.col)) { const q = o.p.distanceToSquared(this.f.pos); if (q < m) { m = q; r = o; } } if (r) return r.p; } return this.nestP;
  }
  tutor() { const T = [[0.3, 'Slide your left thumb to steer', () => Math.abs(this.inp.x) > 0.4], [0, 'Tap FLAP for speed and height', () => this.f.flaps > 2], [0, 'Three of one colour in a row makes a trio!', () => this.trios > 0], [0, 'Hold DIVE to tuck in and go fast', () => this.f.tuck > 0.7], [0, 'Pink gates are virages: bank with them', () => this.virages > 0 || this.gatesHit > 4], [0, 'Steer hard and tap DIVE to barrel roll', () => this.rolls > 0], [0, 'Fill the yellow bar, then hit RUSH', () => this.f.rush > 0]]; this.tu ??= 0; if (this.t < 1) { if (this.tu >= T.length || this.save.d.tut) return; this.tu = 0; } const q = T[this.tu]; if (!q || this.save.d.tut) return; if (q[2]()) { this.tu++; this.tuT = 0; if (this.tu >= T.length) this.save.d.tut = 1; return; } this.tuT = (this.tuT || 0) + 1 / 60; if (this.tuT > 13) { this.tu++; this.tuT = 0; } this.ui.hint(q[1], 0.5); }

  /** Autopilot, used by the title screen and by the automated playtests. */
  pilot() {
    const f = this.f, D = this.def, Cc = this.world.course, I = this.inp, la = 20 + f.V * 0.62; let t = null; I.tuck = false; I.flap = f.V < 26 && f.energy > 0.2;
    const s = this.s, L = Cc.len;
    if (this.state === 'play' || this.menu) {
      Cc.at(Math.min(s + la, D.closed ? 1e9 : L + 40), a); t = a;
      const g = this.gates[this.next]; if (g && !g.st && g.s - s < la + 12 && g.s - s > 3) t = b.copy(g.pos).addScaledVector(g.t, 6);
      if (D.kind === 'rescue') { const o = this.targets.find(q => !q.st && q.s - s < 85 && q.s - s > -20); if (o) t = o.p; }
      if (D.kind === 'harvest' && !this.goalOpen) { let m = 1e9, r = null; for (const o of this.items) if (!o.st && o.s - s > 14 && o.s - s < 45) { const q = o.s - s + (this.need(o.col) ? 0 : 60) + (o.col === (this.slots[0] ?? o.col) ? 0 : 22) + Math.abs(a.copy(o.p).sub(f.pos).dot(f.right)) * 0.6; if (q < m) { m = q; r = o; } } if (r && !(g && g.s - s < 35 && g.s > s)) t = r.p; else if (!r && s > L - 60) t = this.target(); else if (!r) t = t === a ? Cc.at(s + la, a) : t; }
      if (D.kind === 'eggs') { const o = this.targets.find(q => !q.st && q.s - s < 110 && q.s - s > -10); if (o) { t = c.copy(o.p).setY(o.p.y + 21); this.predict(d); if (Math.hypot(d.x - o.p.x, d.z - o.p.z) < 6.5) this.dropEgg(); } if (s > L - 40 && !this.goalOpen) { this.s = 0; } }
      if (D.kind === 'stunt' && !this.goalOpen && this.state === 'play' && !f.trick && !(g && g.s - s < 34 && g.s > s) && f.alt > 9 && Math.abs(f.phi) < 0.4 && !(this.botT > this.clock)) { this.botT = this.clock + 2.6; if (this.last === 'roll' && f.V > 26) { if (f.startTrick(0, 1)) this.inv = 0.2; } else if (this.last !== 'roll' && f.startTrick(this.clock % 2 > 1 ? 1 : -1, 0)) this.inv = 0.45; }
      if (this.crow && this.crow.hp > 0 && this.crow.sh > 0) { I.flap = f.energy > 0.3 && f.V < 34; if (this.meter >= 1) this.startRush(); }
      if (this.crow && this.crow.hp > 0 && this.crow.sh <= 0) { const k = this.crow, gp = k.s - s; I.flap = f.energy > 0.15 && f.V < (gp > 40 ? 38 : 34); if (gp < 40) { t = Cc.at(k.s + 8, c).lerp(k.p, 0.8); } if (this.meter >= 1 && gp < 90) this.startRush(); }
      if (this.goalOpen && this.nest.visible && (D.closed ? f.pos.distanceTo(this.nestP) < 90 : s > L - 70)) t = this.nestP;
      if (this.goalOpen && !D.closed && s > L - 6 && f.pos.distanceTo(this.nestP) > 12) t = this.nestP;
      for (const w of this.walls) if (!w.st && !this.goBack && w.s - s < 62 && w.s - s > 2) t = b.copy(w.hole).addScaledVector(w.t, 5); if (this.roll && this.roll.gap < 50) I.flap = f.energy > 0.15 && f.V < 38;
      if (D.kind === 'race' || D.kind === 'endless') I.flap = f.energy > 0.35 && f.V < 35; if (D.kind === 'duel') { I.flap = f.energy > 0.2 && f.V < 38; if (this.meter >= 1) this.startRush(); }
    }
    if (!t) { I.x = I.y = 0; return; } if (this.goalOpen) this.goBack = false; else if (!D.closed && s > L - 25 && D.kind !== 'eggs') this.goBack = true; if (this.goBack) { t = d.copy(this.runner?.on ? this.nestP : this.target()); const q = Math.hypot(t.x - f.pos.x, t.z - f.pos.z); if (q > 60) t.y += Math.min(45, (q - 60) * 0.6); const off = Math.abs(wrapPi(Math.atan2(f.vel.x, f.vel.z) - Math.atan2(t.x - f.pos.x, t.z - f.pos.z))); if (q < 75 && off > 1.1 && !(this.ext > this.clock)) this.ext = this.clock + 2.2; if (this.ext > this.clock && q < 110) t.copy(f.pos).addScaledVector(f.vel, 3).setY(f.pos.y + 25); /* too tight to turn: extend, then come back round */ } c.copy(t).sub(f.pos); this.dodge(c); const h = wrapPi(Math.atan2(f.vel.x, f.vel.z) - Math.atan2(c.x, c.z)); I.x = clamp(h * 2.6, -1, 1); I.y = clamp(Math.atan2(c.y, Math.hypot(c.x, c.z)) * 1.35, -1, 1); if (f.V < 20) I.y = Math.min(I.y, 0.2);
  }
  /** Autopilot look-ahead: bend the wanted direction c around terrain, scenery and hazards. */
  dodge(c) {
    const f = this.f, W = this.world, y0 = Math.atan2(f.vel.x, f.vel.z), h = Math.hypot(f.vel.x, f.vel.z), p = this.dv ||= V(), line = W.course.at(this.s + 18 + f.V * 0.6, this.lv ||= V()).sub(f.pos); let bc = 1e9, bx = c.x, by = c.y, bz = c.z;
    const tryDir = (x, y, z, k) => { const l = Math.hypot(x, z) || 1, dy = clamp(wrapPi(Math.atan2(x, z) - y0), -1.2, 1.2), cl = clamp(y / l, -0.6, 0.6); for (const q of [0.25, 0.5, 0.75, 1.05]) { const w = y0 + dy * Math.min(1, q * 0.9) * 0.6; p.set(f.pos.x + Math.sin(w) * h * q, f.pos.y + cl * h * q * 0.85, f.pos.z + Math.cos(w) * h * q); if (W.ground(p.x, p.z) > p.y - 1.2) k += 7; const s = W.scenery(p, 1, 3); if (s && s.d < 0.7) k += 8; for (const z of this.haz) if (!z.st && z.p.distanceToSquared(p) < 25) k += 4; } if (k < bc) { bc = k; bx = x; by = y; bz = z; } };
    tryDir(c.x, c.y, c.z, 0); if (bc < 1) return; const wx = c.x, wy = c.y, wz = c.z, l = Math.hypot(wx, wz), yw = Math.atan2(wx, wz); tryDir(line.x, line.y, line.z, 0.8);
    for (const o of [-0.3, 0.3, 0, -0.6, 0.6, -1, 1]) for (const u of [0.35, 0, -0.25]) tryDir(Math.sin(yw + o) * l, wy + u * l, Math.cos(yw + o) * l, 1 + Math.abs(o) * 2 + Math.abs(u) * 2); c.set(bx, by, bz);
  }
  predict(o) { a.copy(this.f.pos).addScaledVector(this.f.up, -1); b.copy(this.f.vel).multiplyScalar(0.92); b.y -= 5; for (let i = 0; i < 60; i++) { b.y -= GRAV * 1.35 * 0.07; a.addScaledVector(b, 0.07); if (a.y <= this.world.h(a.x, a.z)) break; } return o.copy(a); }

  // ------------------------------------------------------------------ presentation
  /** Where the chicken turns its head: the next thing worth flying to. */
  lookAt() { const T = this.menu ? null : this.target(); if (!T || this.state !== 'play') return null; a.copy(T).sub(this.f.pos).normalize(); return a.dot(this.f.fwd) < 0.1 ? null : [clamp(-a.dot(this.f.right), -0.8, 0.8), clamp(a.y - this.f.fwd.y, -0.6, 0.6)]; }
  poseGhost(t) { const g = this.ghost, P = g.p, u = this.t / 0.25, i = Math.floor(u) * 3; g.m.visible = this.state === 'play' && i + 5 < P.length; if (!g.m.visible) return; const k = u % 1; g.m.position.set(lerp(P[i], P[i + 3], k), lerp(P[i + 1], P[i + 4], k), lerp(P[i + 2], P[i + 5], k)); const d2 = g.m.position.distanceTo(this.gfx.cam.position); g.m.userData.mat.uniforms.uAlpha.value = 0.45 * smooth(7, 16, d2); g.m.rotation.y = Math.atan2(P[i + 3] - P[i], P[i + 5] - P[i + 2]); poseChicken(g.m, t, { flap: 0, tuck: 0, phi: 0, alpha: 0, sx: 0, sy: 0 }); }
  frame(dt) {
    const f = this.f, G = this.gfx, cam = G.cam, t = this.clock; if (!this.world) return; U.uTime.value = t; G.fx.update(dt, cam.position);
    const B = this.bird; poseChicken(B, t, { flap: clamp(f.flapT / 0.26), tuck: this.state === 'won' ? smooth(0.8, 1.2, this.endT) * 0.9 : f.trick?.kind === 'roll' ? 0.7 : f.tuck, phi: f.phi, alpha: f.alpha, sx: this.inp.x, sy: this.inp.y, land: this.state === 'won' ? smooth(0, 0.4, this.endT) : 0, run: this.state === 'play' && f.alt < 4 && !f.trick, effort: clamp((27 - f.V) / 9) * 0.7 + clamp(f.gamma * 1.3) * 0.6, hurt: this.state === 'mash' ? 0.5 : this.state === 'lost' ? 0.6 : this.inv > 0.9 && this.hurt > 0 ? this.hurt : 0, dance: this.state === 'won' ? Math.max(0, this.endT - 0.9) : 0, squash: this.squash, look: this.lookAt(), cluck: this.state === 'ready' && this.stateT > 1.2 }); this.squash *= 1 - damp(9, dt);
    B.matrix.copy(f.mat); if (this.state === 'lost') B.matrix.multiply(M.makeRotationFromEuler(new THREE.Euler(this.spinL, this.spinL * 0.6, 0))); const sc = 1.12 * (1 + 0.1 * Math.max(0, f.flapT)); B.matrix.scale(S.set(sc, sc, sc)).setPosition(f.pos); B.visible = !(this.inv > 0 && this.inv < 1.7 && this.crashes && !f.trick && Math.floor(t * 14) % 2); B.userData.mat.uniforms.uFlash.value = f.rush > 0 ? 0.25 + 0.2 * Math.sin(t * 20) : 0;
    const gy = this.world.ground(f.pos.x, f.pos.z); U.uSh.value.set(f.pos.x, f.pos.z, clamp(1.7 + (f.pos.y - gy) * 0.03, 1.7, 4), clamp(0.6 - (f.pos.y - gy) * 0.006, 0.25, 0.6)); U.uShY.value = f.pos.y;
    this.bubble.visible = this.shield > 0; this.bubble.position.copy(f.pos); this.bubble.rotation.y = t;
    const lift = clamp((Math.abs(f.n) - 1.7) / 1.6) + (f.rush > 0 ? 1 : 0) + clamp((f.V - 46) / 12); [-1, 1].forEach((k, i) => { a.copy(f.pos).addScaledVector(f.right, k * 2.1 * (1 - f.tuck * 0.6)).addScaledVector(f.fwd, -0.4); const TR = this.trail, tc = hex(f.rush > 0 ? 0xffcc40 : TR.c[Math.floor(t * 9 + i * (TR.w ? 1 : 0)) % TR.c.length]); this.rib[i].push(a, f.up, clamp(Math.max(lift, TR.id === 'white' ? 0 : 0.75)) * 0.8, tc); this.rib[i].mat.uniforms.c.value.set(1, 1, 1); if (dt && TR.p && this.state === 'play' && Math.random() < dt * 13) G.fx.add(a.x, a.y, a.z, f.vel.x * 0.35 + (Math.random() - 0.5) * 3, f.vel.y * 0.35 + (Math.random() - 0.5) * 3, f.vel.z * 0.35 + (Math.random() - 0.5) * 3, TR.s, 0.9, TR.p[(Math.random() * TR.p.length) | 0], TR.g, 1); this.rib[i].update(); });
    if (f.rush > 0) for (let k = 0; k < 2; k++) G.fx.add(f.pos.x, f.pos.y, f.pos.z, (Math.random() - 0.5) * 6, (Math.random() - 0.5) * 6, (Math.random() - 0.5) * 6, 0.9, 0.7, CONF[(Math.random() * 5) | 0], 0, 1);
    const bd = this.bud; if (bd) { bd.m.position.copy(bd.p); bd.ang += wrapPi((bd.dir ?? 0) - bd.ang) * damp(9, dt); bd.m.rotation.set(-f.gamma * 0.5, bd.ang + (bd.happy > 0 ? bd.happy * 12 : 0), bd.job ? 0 : f.phi * 0.5, 'YXZ'); }
    if (this.state === 'lost' && !this.menu && Math.random() < dt * 14) { const q = t * 7; G.fx.add(f.pos.x + Math.cos(q) * 1.6, f.pos.y + 1.7, f.pos.z + Math.sin(q) * 1.6, 0, 0.6, 0, 0.45, 0.5, 0xffe14a, 0, 0); }
    const ng = this.gates[this.next]; if (ng && !ng.st && this.state === 'play') { const q = ng.pk * (1 + 0.045 * Math.sin(t * 6.5)); M.makeBasis(a.copy(ng.right).negate().multiplyScalar(ng.rx * ng.k * q / 10), b.copy(ng.up).multiplyScalar(ng.ry * ng.k * q / 10), ng.t).setPosition(ng.pos); this.gm.setMatrixAt(this.next, M); this.gm.instanceMatrix.needsUpdate = true; }
    if (this.state === 'won') { const q = Math.exp(-this.endT * 3.4) * Math.cos(this.endT * 17) * 0.13; this.nest.scale.set(1 + q, 1 - q, 1 + q); } else this.nest.scale.setScalar(1);
    this.drawMore(t); this.drawIdeas(t, dt);
    // spinning things
    Q.setFromAxisAngle(UP, t * 2.4); const p = cam.position; for (let i = 0; i < this.items.length; i++) { const o = this.items[i]; if (o.st === 2) { this.im.setMatrixAt(i, HIDE); continue; } const q = o.p.distanceToSquared(p); if (q > 420 * 420) { this.im.setMatrixAt(i, HIDE); continue; } const s = 1.25 + (o.col === this.slots[0] ? 0.25 + 0.12 * Math.sin(t * 9) : 0); this.im.setMatrixAt(i, M.compose(a.copy(o.p).setY(o.p.y + Math.sin(t * 3 + o.ph) * 0.35), Q, S.set(s, s, s))); } this.im.instanceMatrix.needsUpdate = true;
    this.pows.forEach(o => { o.m.position.copy(o.p); o.m.rotation.y = t * 2; }); if (this.gold) { this.gold.m.position.copy(this.gold.p); this.gold.m.rotation.y = t * 1.6; } if (this.rival) { const k = this.rival; k.m.position.copy(k.p); this.world.course.tan(k.s, a); k.m.rotation.set(-Math.asin(clamp(a.y, -1, 1)), Math.atan2(a.x, a.z), this.world.course.bankAt(k.s) * 0.8, 'YXZ'); poseChicken(k.m, t * 1.1, { flap: (t * 2.2) % 1 > 0.5 ? 0 : 1 - ((t * 2.2) % 1) * 2, tuck: 0, phi: 0, alpha: 0.05, sx: 0, sy: 0 }); k.m.visible = !(k.stun > 0 && Math.floor(t * 12) % 2); }
    if (this.ghost) this.poseGhost(t); if (this.crow) this.crow.m.visible = this.crow.hp > 0 && !(this.crow.inv > 0 && Math.floor(t * 12) % 2);
    this.hist.unshift(f.pos.clone()); if (this.hist.length > 240) this.hist.pop(); let n = 0; this.targets.forEach((o, i) => { if (this.def.kind === 'rescue') { if (o.st) { n++; const h = this.hist[Math.min(this.hist.length - 1, n * 7 + 3)]; o.p.lerp(a.copy(h).setY(h.y + Math.sin(t * 9 + i) * 0.4), damp(14, dt)); Q.setFromAxisAngle(UP, Math.atan2(f.fwd.x, f.fwd.z)); } else Q.setFromAxisAngle(UP, Math.atan2(f.pos.x - o.p.x, f.pos.z - o.p.z)); const s = o.st ? 1 : 2.2; this.tm.setMatrixAt(i, M.compose(a.copy(o.p).setY(o.p.y + (o.st ? 0 : Math.abs(Math.sin(t * 5 + i)) * 1)), Q, S.set(s, s, s))); } else this.tm.setMatrixAt(i, o.st ? HIDE : M.compose(o.p, Q.setFromAxisAngle(UP, i), S.set(1, 1, 1))); }); this.tm.instanceMatrix.needsUpdate = true;
    this.marker.visible = this.def.kind === 'eggs' && this.state === 'play' && !this.goalOpen; if (this.marker.visible) { this.predict(d); const on = this.targets.some(o => !o.st && Math.hypot(o.p.x - d.x, o.p.z - d.z) < 8); this.marker.position.copy(d).setY(d.y + 1.2); this.marker.scale.setScalar(on ? 1.25 : 1); this.marker.rotation.y = t * (on ? 5 : 1); }
    if (this.L.petals) for (let k = 0; k < 1; k++) if (Math.random() < 0.5) { a.copy(p).addScaledVector(f.vel, 0.9); G.fx.add(a.x + (Math.random() - 0.5) * 60, a.y + (Math.random() - 0.3) * 30, a.z + (Math.random() - 0.5) * 60, 2, this.L.rise ? 4 : -2.5, 2, 0.45, 2.5, this.L.petals, 0, 0); }
    // chase camera: lags the turn, leans with it, opens up with speed
    let k = f.trick?.kind === 'loop' ? f.trick.h : a.copy(f.vel).normalize(); d.copy(k); if (this.state === 'won' || this.state === 'lost') d.copy(f.fwd).setY(0).normalize(); d.y *= 0.72; d.normalize(); this.camDir.lerp(d, damp(f.trick?.kind === 'loop' ? 2 : 4.6, dt)).normalize();
    this.pull = lerp(this.pull || 0, f.boost > 0 || f.rush > 0 ? 2.2 : f.tuck * 1.2, damp(2.2, dt)); const dist = 10.5 + this.pull + clamp((f.V - 30) / 40) * 2.5 + (f.rush > 0 ? 1.5 : 0) + (cam.aspect < 1 ? 5 : 0), won = this.state === 'won';
    if (this.menu) { const q = t * 0.16; b.set(Math.sin(q) * 9.5, 2.4 + Math.sin(t * 0.3) * 1.6, Math.cos(q) * 9.5).add(f.pos); }
    else if (this.state === 'ready') { const e = 1 - smooth(0, 1.45, this.stateT), q = Math.atan2(-this.camDir.x, -this.camDir.z) + e * 2.5, r = dist * (1 - e * 0.42); b.set(Math.sin(q) * r, 3.7 - e * 2.3, Math.cos(q) * r).add(f.pos); }
    else if (won) { const q = Math.atan2(this.camDir.x, this.camDir.z) + Math.PI + this.endT * 0.5; b.set(Math.sin(q) * 15, 7, Math.cos(q) * 15).add(f.pos); } else b.copy(f.pos).addScaledVector(this.camDir, -dist).addScaledVector(UP, 3.7);
    if (!this.camPos) this.camPos = b.clone(); this.camPos.lerp(b, this.menu || !won ? 1 : damp(3, dt)); b.copy(this.camPos); b.y = Math.max(b.y, this.world.ground(b.x, b.z) + 2.2);
    for (let q = 0.25; q < 1; q += 0.25) { c.lerpVectors(f.pos, b, q); const h = this.world.h(c.x, c.z) + 1.6; if (h > c.y) b.y = Math.max(b.y, Math.min(b.y + 14, h + 1.5)); }
    if (this.photo) { const P = this.photo; b.set(Math.sin(P.q) * Math.cos(P.p), Math.sin(P.p), Math.cos(P.q) * Math.cos(P.p)).multiplyScalar(P.r).add(f.pos); b.y = Math.max(b.y, this.world.ground(b.x, b.z) + 0.8); }
    this.shake = Math.max(0, this.shake - dt * 2.2); const sh = this.shake * this.shake * 0.9 + f.stall * 0.08 + clamp((f.V - 50) / 200) * 0.3; b.x += (Math.random() - 0.5) * sh; b.y += (Math.random() - 0.5) * sh; b.z += (Math.random() - 0.5) * sh; cam.position.copy(b);
    this.camRoll += ((this.menu || won ? 0 : f.phi * 0.36) - this.camRoll) * damp(6, dt); if (this.menu) c.copy(f.pos).addScaledVector(b.set(Math.cos(t * 0.16), 0, -Math.sin(t * 0.16)), cam.aspect > 1 ? -3.4 : 0); else if (won) c.copy(f.pos); else c.copy(f.pos).addScaledVector(this.camDir, this.state === 'ready' ? 15 * smooth(0.3, 1.45, this.stateT) : 15).addScaledVector(UP, 0.6).addScaledVector(f.right, Math.sin(f.phi) * 2.6 * (this.state === 'play' ? 1 : 0));
    if (this.photo) c.copy(f.pos); cam.up.set(0, 1, 0); cam.lookAt(c); if (!this.photo) cam.rotateZ(-this.camRoll); const fv = (cam.aspect < 1 ? 74 : 60) + clamp((f.V - 26) / 40) * 9 + (f.rush > 0 ? 7 : 0); this.fov = lerp(this.fov ?? fv, fv, damp(4, dt)); if (Math.abs(cam.fov - this.fov) > 0.01) { cam.fov = this.fov; cam.updateProjectionMatrix(); } cam.updateMatrixWorld();
    this.world.update(cam, t); const u = G.post.uniforms; this.white = Math.max(0, this.white - dt * 1.8); u.uWhite.value = this.white; u.uHurt.value = this.hurt * 0.7; u.uRush.value += ((f.rush > 0 ? 1 : clamp((f.V - 46) / 26) * 0.6) - u.uRush.value) * damp(6, dt); u.uGray.value += ((this.state === 'lost' && !this.menu ? 0.75 : 0) - u.uGray.value) * damp(3, dt);
    this.au.layer = this.menu ? 0 : f.rush > 0 ? 2 : this.combo > 11 ? 1.5 : this.combo > 3 ? 1 : 0; this.au.windAt(f.V, this.state === 'play'); G.render();
  }
}
Object.defineProperties(Game.prototype, Object.getOwnPropertyDescriptors(More)); Object.defineProperties(Game.prototype, Object.getOwnPropertyDescriptors(Ideas));
export const kindGoal = (d, L) => KIND[d.kind].goal(d, L);
