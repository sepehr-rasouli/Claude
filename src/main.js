// App shell: boot, main loop, flow between menus and flights.
import { Gfx } from './gfx.js';
import { Audio } from './audio.js';
import { Save } from './save.js';
import { Game } from './game.js';
import { UI } from './ui.js';
import { LANDS, LEVELS, KIND } from './lands.js';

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
  menuScene() { const G = this.game, land = Math.floor(this.save.nextLevel / 3); G.menu = true; if (G.def?.kind !== 'demo' || G.def.land !== land) G.load({ kind: 'demo', land, seed: 4242 + land, closed: true, loop: 2600, curvy: 0.4, gateR: 10, haz: 0, goal: 0, t: 0, i: -1 }); else G.reset(); G.state = 'play'; this.audio.play(LANDS[land], land + 1); this.ui.hud.className = ''; }
  async fly(D) { this.audio.unlock(); this.ui.loading(D, LANDS[D.land]); this.ui.hud.className = ''; this.busy = true; await wait(60); const G = this.game; G.menu = false; G.load(D); this.audio.play(LANDS[D.land], D.i + 2); this.launch(); }
  launch() { this.busy = false; this.paused = false; this.ui.hide(); this.ui.release(); this.ui.startHud(); const D = this.game.def; this.ui.banner(D.twist ? D.twist.name : D.name, 'intro'); if (D.i !== 0) this.ui.hint(D.twist ? D.twist.desc : KIND[D.kind].tip, 4); }
  endless() { const now = new Date(), d = now.getFullYear() * 400 + now.getMonth() * 32 + now.getDate(), n = Math.floor(this.save.nextLevel / 3) + 1; return this.fly({ kind: 'endless', therm: 1, land: d % n, seed: 9000 + d, closed: true, loop: 3100, curvy: 0.85, gateR: 10, haz: 8, goal: 0, t: 0.5, i: 900 + d % n, name: 'Forever Flight' }); }
  twist() { this.fly(this.save.twist); }
  free(land) { const now = new Date(); return this.fly({ kind: 'free', therm: 1.4, land, seed: 7000 + land * 13 + now.getDate(), closed: true, loop: 3000, curvy: 0.5, gateR: 11, haz: 0, goal: 0, t: 0.2, i: 800 + land, name: 'Free flight' }); }
  /** Forever Flight hands out a lucky feather every few gates: the flight waits while you choose. */
  offer(list) { this.paused = true; this.ui.release(); this.ui.feathers(list); this.audio.power(); this.audio.windAt(0, false); }
  take(id) { if (!this.paused) return; this.game.takeFeather(id); this.resume(); }
  again() { this.game.reset(); this.launch(); }
  pause() { if (this.paused || !['play', 'ready', 'mash'].includes(this.game.state) || this.game.menu) return; this.paused = true; this.ui.release(); this.ui.pause(); this.audio.windAt(0, false); }
  resume() { this.paused = false; this.ui.hide(); }
  quit() { this.paused = false; const L = this.game.def; if (L.kind === 'free') { const r = this.save.bank(this.game, false); if (r.coins) this.ui.toast(`Lovely flight. +${r.coins} corn coins`); } this.menuScene(); L.kind === 'free' ||  L.kind === 'endless' || L.twist ? this.ui.title() : this.ui.map(); }
  back() { const m = this.ui.scr.querySelector('.modal [data-a="shut"]'); if (m) return m.click(), true; if (this.ui.at === 'feathers') return true; if (this.paused) return this.resume(), true; if (!this.game.menu && ['play', 'ready', 'mash'].includes(this.game.state)) return this.pause(), true; if (this.ui.at === 'results') return this.quit(), true; if (this.ui.at !== 'title') return this.ui.title(), true; return false; }
  ended(win) { if (this.game.bot || this.game.menu) return; const r = this.save.bank(this.game, win); this.ui.release(); setTimeout(() => { this.ui.hud.className = ''; this.ui.results(r); }, win ? 1900 : 900); }
  /** Advance the simulation by dt in fixed steps, independent of drawing. */
  sim(dt) { const G = this.game, n = Math.ceil(Math.min(dt, 0.1) * 120 - 1e-6), H = Math.min(dt, 0.1) / n; for (let q = 0; q < n; q++) { if (G.menu || G.bot) G.pilot(); if (G.menu) { G.time = 99; G.hp = 3; G.energy = 1; } G.step(H); } }
  loop(ts) { requestAnimationFrame(t => this.loop(t)); const dt = Math.min(0.05, (ts - (this.ts || ts)) / 1000); this.ts = ts; if (this.busy || this.halt) return; this.ui.poll(dt); const G = this.game, k = this.rate; G.slow = Math.max(0, (G.slow || 0) - dt); if (!this.paused) this.sim(dt * k); G.frame(this.paused ? 0 : dt * k); if (!this.paused) this.ui.update(dt); }
  async start() { await document.fonts?.ready?.catch?.(() => {}); this.menuScene(); this.ui.title(); document.getElementById('boot')?.remove(); requestAnimationFrame(t => this.loop(t)); }
}
const go = () => { try { window.app = new App(); window.app.start(); } catch (e) { console.error(e); const b = document.getElementById('boot'); if (b) b.textContent = 'This device could not start 3D graphics (WebGL 2 is needed).'; } };
setTimeout(go, 30);
