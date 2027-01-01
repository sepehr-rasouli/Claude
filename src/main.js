// App shell: boot, main loop, flow between menus and flights.
import { Gfx } from './gfx.js';
import { Audio } from './audio.js';
import { Save } from './save.js';
import { Game, FEATHERS } from './game.js';
import { UI } from './ui.js';
import { LANDS, LEVELS, KIND, CROWN } from './lands.js';
import { journeyDef, schoolDef, SCHOOL, SKIES } from './more.js';

const featherPick = () => [...FEATHERS].filter(q => q.id !== 'time').sort(() => Math.random() - 0.5).slice(0, 3);
const wait = ms => new Promise(r => setTimeout(r, ms));
class App {
  constructor() {
    this.levels = LEVELS; this.save = new Save(); this.gfx = new Gfx(document.getElementById('c')); this.audio = new Audio(); this.game = new Game(this.gfx, this.audio, this.save); this.ui = new UI(this); this.applySettings(); this.acc = 0; this.paused = false;
    addEventListener('resize', () => this.gfx.resize()); document.addEventListener('visibilitychange', () => { if (document.hidden) { if (['play', 'ready', 'mash'].includes(this.game.state)) this.pause(); this.audio.pause(true); } else this.audio.pause(false); });
    for (const k of ['pointerdown', 'touchend']) addEventListener(k, () => this.audio.unlock(), { passive: true }); addEventListener('contextmenu', e => e.preventDefault()); window.__back = () => this.back();
    this.gfx.canvas.addEventListener('webglcontextlost', e => { e.preventDefault(); location.reload(); });
  }
  applySettings() { const S = this.save.d.set; this.audio.music = S.music; this.audio.sfx = S.sfx; this.audio.setVol(); if (this.gfx.lines !== S.lines) { this.gfx.lines = S.lines; this.gfx.resize(); } this.ui.hud.classList.toggle('lefty', S.lefty); window.ChickyNative?.setTilt?.(!!S.tilt); }
  buzz(ms) { if (!this.save.d.set.haptic || this.game.menu || this.game.bot) return; if (window.ChickyNative) window.ChickyNative.vibrate(ms); else try { navigator.vibrate?.(ms); } catch { /* unsupported */ } }
  /** Real seconds to flight seconds: the speed setting, plus short slow-motion moments. */
  get rate() { const G = this.game; return (G.menu ? 0.9 : 0.9 * this.save.d.set.speed) * (G.slow > 0 ? 0.35 : 1); }
  menuScene() { const G = this.game, land = Math.floor(this.save.nextLevel / 3); G.menu = true; if (G.def?.kind !== 'demo' || G.def.land !== land) G.load({ kind: 'demo', land, seed: 4242 + land, closed: true, loop: 2600, curvy: 0.4, gateR: 10, haz: 0, goal: 0, t: 0, i: -1, day: ((new Date().getHours() + 12) % 24) / 24 }); else G.reset(); G.state = 'play'; this.audio.play(LANDS[land], land + 1); this.ui.hud.className = ''; }
  async fly(D) { this.audio.unlock(); this.ui.loading(D, LANDS[D.land]); this.ui.hud.className = ''; this.busy = true; await wait(60); const G = this.game; G.menu = false; G.load(D); this.audio.play(LANDS[D.land], D.i + 2); this.launch(); }
  launch() { this.busy = false; this.paused = false; this.ui.hide(); this.ui.release(); this.ui.startHud(); const D = this.game.def; this.ui.banner(D.twist ? D.twist.name : D.name, 'intro'); if (D.i !== 0) this.ui.hint(D.twist ? D.twist.desc : D.kind === 'school' ? SCHOOL[D.lesson].how : D.stage && D.sky ? `${SKIES[D.sky].name}. ${SKIES[D.sky].desc}` : KIND[D.kind].tip, D.kind === 'school' ? 7 : 4); }
  endless() { const now = new Date(), d = now.getFullYear() * 400 + now.getMonth() * 32 + now.getDate(), n = Math.floor(this.save.nextLevel / 3) + 1; return this.fly({ kind: 'endless', therm: 1, land: d % n, seed: 9000 + d, closed: true, ideas: ['route', 'bubbles'], loop: 3100, curvy: 0.85, gateR: 10, haz: 8, goal: 0, t: 0.5, i: 900 + d % n, name: 'Forever Flight' }); }
  twist() { this.fly(this.save.twist); }
  /** Unlimited Journey: start anywhere you have been, or pick up the saved flight. */
  async journey(land) { const run = { start: +land, stage: 0, seed: 1 + Math.floor(Math.random() * 9000) }; this.dropRun(); this.run = run; await this.fly(journeyDef(run)); this.stamp(); }
  /** Starting afresh over a saved journey still pays out what that one had earned. */
  dropRun() { const d = this.save.d, k = d.run?.keep; if (!k) return; const n = Math.round(k.got * 0.7 + k.trios * 4 + k.goalsDone * 15); d.coins += n; d.far = Math.max(d.far, Math.round(k.dist)); d.run = null; this.save.write(); this.ui.toast(`Last journey paid out: +${n} coins`); }
  async resumeRun() { const r = this.save.d.run; if (!r) return; this.run = { start: r.start, stage: r.stage, seed: r.seed }; await this.fly(journeyDef(this.run)); this.game.restore(r.keep); this.stamp(); }
  school(k) { return this.fly(schoolDef(+k)); }
  /** Through the portal: build the next land and carry the flight on. */
  async warp() {
    const G = this.game, D = G.def, keep = G.carry(); if (D.kind === 'free') { await this.fly({ ...D, land: (D.land + 1) % LANDS.length, i: 800 + (D.land + 1) % LANDS.length, seed: D.seed + 13 }); G.restore(keep); return; }
    this.run.stage++; keep.lands = this.run.stage + 1; if (keep.hp < keep.maxHp) keep.hp++; this.save.d.run = { ...this.run, keep }; this.save.write(); await this.fly(journeyDef(this.run)); G.restore(keep); this.stamp(); if (!G.bot) this.offer(featherPick());
  }
  stamp() { const d = this.save.d, L = this.game.def.land; if (this.game.bot || d.stamps[L]) return; d.stamps[L] = 1; d.coins += 80; const n = this.save.award(); this.save.write(); setTimeout(() => this.ui.toast(n.length ? `${n[0]} joined the coop!` : `New passport stamp: ${LANDS[L].name}. +80`), 4600); }
  photo(on) { const G = this.game; if (on) { const v = G.gfx.cam.position.clone().sub(G.f.pos), r = v.length(); G.photo = { r: Math.min(r, 9), q: Math.atan2(v.x, v.z), p: Math.asin(v.y / r) }; this.ui.photo(); } else { G.photo = null; this.ui.hud.classList.remove('off'); this.ui.pause(); } }
  free(land, day = 0) { const now = new Date(); return this.fly({ kind: 'free', day: +day < 0 ? 0 : +day, cycle: +day < 0, therm: 1.4, land, seed: 7000 + land * 13 + now.getDate(), closed: true, ideas: [['bubbles', 'bounce', 'route'], ['runaway', 'bounce', 'bubbles'], ['route', 'runaway', 'wall']][land % 3], loop: 3000, curvy: 0.5, gateR: 11, haz: 0, goal: 0, t: 0.2, i: 800 + land, name: 'Free flight' }); }
  /** Forever Flight hands out a lucky feather every few gates: the flight waits while you choose. */
  offer(list) { if (!['play', 'ready'].includes(this.game.state)) return; this.paused = true; this.ui.release(); this.ui.feathers(list); this.audio.power(); this.audio.windAt(0, false); }
  take(id) { if (!this.paused) return; this.game.takeFeather(id); if (this.game.def.kind === 'journey' && this.save.d.run) { this.save.d.run.keep = this.game.carry(); this.save.write(); } this.resume(); }
  /** Carry on from the halfway nest after a loss. */
  half() { this.game.rewind(); this.launch(); this.ui.banner('Halfway nest', 'intro'); }
  crown(i) { const D = LEVELS[i]; return this.fly({ ...D, twist: CROWN, haz: Math.round(D.haz * 1.4) + 1, gateR: D.gateR * 0.86 }); }
  again() { const D = this.game.def; if (D.kind === 'journey') return this.journey(this.run.start); this.game.reset(); this.launch(); }
  pause() { if (this.paused || !['play', 'ready', 'mash'].includes(this.game.state) || this.game.menu) return; this.paused = true; this.ui.release(); this.ui.pause(); this.audio.windAt(0, false); }
  resume() { this.paused = false; this.ui.hide(); }
  quit() { this.paused = false; const L = this.game.def; if (L.kind === 'free' || L.kind === 'journey' && L.stage === 0 && !this.game.done) { const r = this.save.bank(this.game, false); if (r.coins) this.ui.toast(`Lovely flight. +${r.coins} corn coins`); } else if (L.kind === 'journey' && !this.game.done) this.ui.toast(`Journey saved at land ${L.stage + 1}`); this.menuScene(); ['free', 'endless', 'journey'].includes(L.kind) ? this.ui.unlimited() : L.kind === 'school' ? this.ui.school() : L.twist && L.twist.id !== 'crown' ? this.ui.title() : this.ui.map(); }
  back() { if (this.busy) return true; const m = this.ui.scr.querySelector('.modal [data-a="shut"]'); if (m) return m.click(), true; if (this.ui.at === 'feathers') return true; if (this.game.photo) return this.photo(false), true; if (this.paused) return this.resume(), true; if (!this.game.menu && ['play', 'ready', 'mash'].includes(this.game.state)) return this.pause(), true; if (this.ui.at === 'results') return this.quit(), true; if (this.ui.at !== 'title') return this.ui.title(), true; return false; }
  ended(win) { if (this.game.bot || this.game.menu) return; const r = this.save.bank(this.game, win); this.ui.release(); setTimeout(() => { this.ui.hud.className = ''; this.ui.results(r); }, win ? 1900 : 900); }
  /** Advance the simulation by dt in fixed steps, independent of drawing. */
  sim(dt) { const G = this.game, n = Math.ceil(Math.min(dt, 0.1) * 120 - 1e-6), H = Math.min(dt, 0.1) / n; for (let q = 0; q < n; q++) { if (G.menu || G.bot) G.pilot(); if (G.menu) { G.time = 99; G.hp = 3; G.energy = 1; } G.step(H); } }
  loop(ts) { requestAnimationFrame(t => this.loop(t)); const dt = Math.min(0.05, (ts - (this.ts || ts)) / 1000); this.ts = ts; if (this.busy || this.halt) return; this.ui.poll(dt); const G = this.game, k = this.rate; G.slow = Math.max(0, (G.slow || 0) - dt); if (!this.paused) this.sim(dt * k); G.frame(this.paused ? 0 : dt * k); if (!this.paused) this.ui.update(dt); }
  async start() { await document.fonts?.ready?.catch?.(() => {}); this.menuScene(); this.ui.title(); document.getElementById('boot')?.remove(); requestAnimationFrame(t => this.loop(t)); }
}
const go = () => { try { window.app = new App(); window.app.start(); } catch (e) { console.error(e); const b = document.getElementById('boot'); if (b) b.textContent = 'This device could not start 3D graphics (WebGL 2 is needed).'; } };
setTimeout(go, 30);
