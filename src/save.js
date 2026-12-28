// Progress, economy, missions and daily gifts. Everything is earned by flying; nothing is sold.
import { LEVELS } from './lands.js';
const KEY = 'chicky-wings-v1';
export const UPS = [
  { id: 'wings', name: 'Wing muscle', desc: 'Rolls faster, turns tighter' }, { id: 'lungs', name: 'Big lungs', desc: 'More flaps before you puff out' }, { id: 'speed', name: 'Slick feathers', desc: 'Higher cruising and top speed' },
  { id: 'magnet', name: 'Corn sense', desc: 'Pulls treats in from further away' }, { id: 'fluff', name: 'Extra fluff', desc: 'An extra heart at 1, 3 and 5' }, { id: 'rush', name: 'Rush glands', desc: 'Cluck Rush lasts longer' },
];
export const UPCOST = [150, 350, 700, 1200, 2000];
const POOL = [['items', 'Collect {n} treats', [120, 250, 400]], ['trios', 'Match {n} trios', [6, 14, 25]], ['gates', 'Fly through {n} gates', [20, 45, 80]], ['virages', 'Bank {n} perfect virages', [5, 12, 24]], ['nears', 'Survive {n} near misses', [8, 18, 30]], ['skim', 'Skim the ground for {n} seconds', [15, 40, 80]], ['loops', 'Fly {n} loops', [2, 5, 10]], ['rolls', 'Do {n} barrel rolls', [5, 12, 25]], ['rushes', 'Trigger {n} Cluck Rushes', [2, 5, 9]], ['flights', 'Finish {n} levels', [2, 4, 7]]];
export const RANKS = ['Egg', 'Hatchling', 'Fluffball', 'Fledgling', 'Barn Hopper', 'Wing Cadet', 'Sky Scout', 'Thermal Rider', 'Cloud Skipper', 'Virage Ace', 'Storm Rooster', 'Wing Commander', 'Jet Hen', 'Air Marshal', 'Sky Legend'];
export const xpFor = k => Math.round(500 * Math.pow(k, 1.45));
export const GIFTS = [60, 90, 130, 180, 240, 320, 600];
const day = (o = 0) => { const d = new Date(Date.now() + o * 864e5); return `${d.getFullYear()}-${d.getMonth() + 1}-${d.getDate()}`; };

export class Save {
  constructor() {
    const base = { coins: 0, xp: 0, lv: {}, up: {}, skins: ['classic'], skin: 'classic', gold: {}, set: { music: 0.7, sfx: 0.9, haptic: true, tilt: false, invert: false, assist: true, lines: 300, lefty: false }, daily: { last: '', streak: 0 }, mis: [], stats: {}, best: 0, tut: 0, mseed: 1 };
    let d = {}; try { d = JSON.parse(localStorage.getItem(KEY)) || {}; } catch { /* storage unavailable: play on without it */ }
    this.d = { ...base, ...d, set: { ...base.set, ...d.set }, daily: { ...base.daily, ...d.daily } }; for (const u of UPS) this.d.up[u.id] ??= 0; this.fill();
  }
  write() { try { localStorage.setItem(KEY, JSON.stringify(this.d)); } catch { /* ignore */ } }
  wipe() { try { localStorage.removeItem(KEY); } catch { /* ignore */ } }
  get rank() { let k = 0; while (this.d.xp >= xpFor(k + 1)) k++; return k; }
  get stars() { return Object.values(this.d.lv).reduce((a, l) => a + (l.st[0] + l.st[1] + l.st[2]), 0); }
  get nextLevel() { let i = 0; while (i < 29 && this.d.lv[i]?.st[0]) i++; return i; }
  unlocked(i) { return i === 0 || !!this.d.lv[i - 1]?.st[0]; }
  stat(k, n = 1) { this.d.stats[k] = (this.d.stats[k] || 0) + n; }
  fill() { while (this.d.mis.length < 3) { const used = this.d.mis.map(m => m.k); let p; do { this.d.mseed = (this.d.mseed * 16807 + 7) % 2147483647; p = POOL[this.d.mseed % POOL.length]; } while (used.includes(p[0])); const t = Math.min(2, Math.floor(this.stars / 22)); this.d.mis.push({ k: p[0], n: p[2][t], from: this.d.stats[p[0]] || 0, pay: [100, 170, 260][t] }); } }
  mText(m) { return POOL.find(p => p[0] === m.k)[1].replace('{n}', m.n); }
  mProg(m) { return Math.min(m.n, Math.floor((this.d.stats[m.k] || 0) - m.from)); }
  claim(i) { const m = this.d.mis[i]; if (!m || this.mProg(m) < m.n) return 0; this.d.coins += m.pay; this.d.mis.splice(i, 1); this.fill(); this.write(); return m.pay; }
  get ready() { return this.d.mis.filter(m => this.mProg(m) >= m.n).length; }
  get giftReady() { return this.d.daily.last !== day(); }
  gift() { if (!this.giftReady) return 0; const D = this.d.daily; D.streak = D.last === day(-1) ? D.streak + 1 : 1; D.last = day(); const n = GIFTS[(D.streak - 1) % 7]; this.d.coins += n; this.write(); return n; }
  /** Bank a finished flight. Returns what the results screen should celebrate. */
  bank(G, win) {
    const d = this.d, D = G.def, r0 = this.rank, x0 = d.xp, endless = D.kind === 'endless'; for (const [k, v] of [['items', G.got], ['trios', G.trios], ['gates', G.gatesHit], ['virages', G.virages], ['nears', G.nears], ['skim', G.skimAll], ['loops', G.loops], ['rolls', G.rolls], ['rushes', G.rushes || 0]]) this.stat(k, v); G.rushes = 0;
    let coins = Math.round(G.got * 0.7 + G.trios * 4 + G.virages * 4 + G.score / 250), xp = Math.round(G.score / 12), st = [0, 0, 0], fresh = [0, 0, 0], best = false;
    if (win && !endless) { this.stat('flights'); st = [1, G.score >= D.par ? 1 : 0, G.third() ? 1 : 0]; const o = d.lv[D.i] || { st: [0, 0, 0], sc: 0 }; fresh = st.map((v, i) => (v && !o.st[i] ? 1 : 0)); coins += fresh[0] * 60 + fresh[1] * 40 + fresh[2] * 60; best = G.score > o.sc; d.lv[D.i] = { st: o.st.map((v, i) => v | st[i]), sc: Math.max(o.sc, G.score) }; } else if (!endless) { coins = Math.round(coins * 0.5); xp = Math.round(xp * 0.5); }
    if (endless) { best = G.score > d.best; d.best = Math.max(d.best, G.score); }
    let gold = false; if (G.goldGot && !d.gold[D.i] && win) { d.gold[D.i] = 1; gold = true; coins += 100; }
    d.xp += xp; const up = this.rank - r0; if (up > 0) coins += up * (80 + this.rank * 20); d.coins += coins;
    let king = false; if (LEVELS.every(l => d.lv[l.i]?.st[0]) && !d.skins.includes('king')) { d.skins.push('king'); king = true; }
    this.write(); return { win, coins, xp, x0, st, fresh, best, gold, up, king, score: G.score };
  }
}
