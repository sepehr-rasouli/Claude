// Progress, economy, missions and daily gifts. Everything is earned by flying; nothing is sold.
import { LEVELS, ACT, TWISTS, CROWN } from './lands.js';
import { SKINS, HATLIST, TRAILS, BUDDIES, BUDXP } from './models.js';
import { WORDS, SCHOOL, medal } from './more.js';
import { RNG } from './util.js';
const KEY = 'chicky-wings-v1';
export const UPS = [
  { id: 'wings', name: 'Wing muscle', desc: 'Rolls faster, turns tighter' }, { id: 'lungs', name: 'Big lungs', desc: 'More flaps before you puff out' }, { id: 'speed', name: 'Slick feathers', desc: 'Higher cruising and top speed' },
  { id: 'magnet', name: 'Corn sense', desc: 'Pulls treats in from further away' }, { id: 'fluff', name: 'Extra fluff', desc: 'An extra heart at 1, 3 and 5' }, { id: 'rush', name: 'Rush glands', desc: 'Cluck Rush lasts longer' },
  { id: 'splat', name: 'Bigger yolks', desc: 'Dropped eggs splash wider' }, { id: 'purse', name: 'Deep pockets', desc: '+6% coins from every flight' },
];
export const UPCOST = [150, 350, 700, 1200, 2000];
const POOL = [['items', 'Collect {n} treats', [120, 250, 400]], ['trios', 'Match {n} trios', [6, 14, 25]], ['gates', 'Fly through {n} gates', [20, 45, 80]], ['virages', 'Bank {n} perfect virages', [5, 12, 24]], ['nears', 'Survive {n} near misses', [8, 18, 30]], ['skim', 'Skim the ground for {n} seconds', [15, 40, 80]], ['loops', 'Fly {n} loops', [2, 5, 10]], ['rolls', 'Do {n} barrel rolls', [5, 12, 25]], ['rushes', 'Trigger {n} Cluck Rushes', [2, 5, 9]], ['flights', 'Finish {n} levels', [2, 4, 7]], ['swoops', 'Pull off {n} swoops', [4, 10, 20]], ['tumbles', 'Do {n} tumbles', [3, 7, 14]], ['form', 'Fly with the geese for {n} seconds', [8, 20, 40]], ['km', 'Fly {n} km on journeys', [3, 8, 15]]];
export const RANKS = ['Egg', 'Hatchling', 'Fluffball', 'Fledgling', 'Barn Hopper', 'Wing Cadet', 'Sky Scout', 'Thermal Rider', 'Cloud Skipper', 'Virage Ace', 'Storm Rooster', 'Wing Commander', 'Jet Hen', 'Air Marshal', 'Sky Legend', 'Cloud Baron', 'Reef Runner', 'Night Rooster', 'Brass Wing', 'Pixel Pilot', 'Storm Rider', 'Goose Tamer', 'Sun Chaser', 'Star Hen', 'Living Legend'];
export const xpFor = k => Math.round(500 * Math.pow(k, 1.45));
/** Trophies: k is a lifetime counter (or a getter below), n the target. */
export const TROPHIES = [
  ['First steps', 'Finish 5 levels', 'levels', 5, 100], ['Halfway there', 'Finish 30 levels', 'levels', 30, 600], ['Round the world', 'Finish all 60 levels', 'levels', 60, 2000], ['Perfectionist', 'Get all three stars on 20 levels', 'triples', 20, 1000],
  ['Snack time', 'Collect 1,000 treats', 'items', 1000, 200], ['Bottomless beak', 'Collect 10,000 treats', 'items', 10000, 1200], ['Colour theory', 'Match 100 trios', 'trios', 100, 250], ['Trio tycoon', 'Match 750 trios', 'trios', 750, 1200],
  ['Lean into it', 'Bank 50 perfect virages', 'virages', 50, 300], ['Virage virtuoso', 'Bank 300 perfect virages', 'virages', 300, 1200], ['Too close', 'Survive 100 near misses', 'nears', 100, 300], ['Nerves of eggshell', 'Survive 500 near misses', 'nears', 500, 1200],
  ['Loop the coop', 'Fly 50 loops', 'loops', 50, 300], ['Rotisserie', 'Do 200 barrel rolls', 'rolls', 200, 600], ['Grass stains', 'Skim the ground for 5 minutes', 'skim', 300, 400], ['Lift off', 'Ride thermals for 20 seconds', 'therm', 20, 300],
  ['Fox news', 'Splat 60 foxes', 'foxes', 60, 500], ['Mother hen', 'Rescue 60 chicks', 'chicks', 60, 500], ['Bonk', 'Ram villains 50 times', 'bonks', 50, 500], ['Boss of bosses', 'Beat all 3 bosses', 'bosses', 3, 1000],
  ['Cock of the walk', 'Win 10 rooster duels', 'duels', 10, 600], ['Egg hunter', 'Find 30 golden eggs', 'golds', 30, 800], ['Twist and shout', 'Finish 7 daily twists', 'twists', 7, 700], ['Forever and a day', 'Score 30,000 in Forever Flight', 'forever', 30000, 800],
  ['Full coop', 'Own 20 chickens', 'birds', 20, 1000], ['Dressed to thrill', 'Own 10 hats from the rack', 'hats', 10, 600],
  ['Frequent flyer', 'Fly 10 km in one journey', 'far', 10, 500], ['No fixed address', 'Fly 30 km in one journey', 'far', 30, 1500], ['Passport full', 'Visit all 20 lands on journeys', 'stamps', 20, 1500], ['Top of the class', 'Win 12 gold medals at flight school', 'golds12', 12, 1500], ['Spelling bee', 'Spell 7 daily words', 'words', 7, 700], ['Swoop dreams', 'Pull off 100 swoops', 'swoops', 100, 600], ['One of the flock', 'Fly with the geese for 3 minutes', 'form', 180, 600], ['Goal getter', 'Finish 40 journey goals', 'jgoals', 40, 900],
  ['Crowned', 'Win 10 crown runs', 'crowns', 10, 900], ['Crown jewels', 'Win 40 crown runs', 'crowns', 40, 3000], ['Off the map', 'Fly 15 secret routes', 'routes', 15, 700], ['Wrecking hen', 'Get through 60 cracker walls', 'walls', 60, 600], ['Goose that laid it', 'Catch 15 runaway eggs', 'caught', 15, 700], ['Party popper', 'Sweep 40 balloon bunches', 'sweeps', 40, 600],
].map(([name, desc, k, n, pay], i) => ({ i, name, desc, k, n, pay }));
/** Star chests: total stars needed and what is inside. */
export const CHESTS = [[8, 150], [20, 250], [35, 350], [50, 500], [65, 600], [80, 750], [95, 900], [110, 1100], [130, 1400], [150, 1800], [170, 2500]];
export const EGGCOST = 450;
export const GIFTS = [60, 90, 130, 180, 240, 320, 600];
const day = (o = 0) => { const d = new Date(Date.now() + o * 864e5); return `${d.getFullYear()}-${d.getMonth() + 1}-${d.getDate()}`; };

export class Save {
  constructor() {
    const base = { coins: 0, xp: 0, lv: {}, up: {}, skins: ['classic'], skin: 'classic', gold: {}, set: { music: 0.7, sfx: 0.9, haptic: true, tilt: false, invert: false, assist: true, lines: 300, lefty: false, speed: 1 }, daily: { last: '', streak: 0 }, mis: [], stats: {}, hats: [], hat: 'own', trails: ['white'], trail: 'white', troph: {}, chest: 0, ghost: {}, twist: '', bud: 'peep', buds: {}, fail: {}, far: 0, stamps: {}, run: null, crown: {}, school: {}, word: { day: '', got: [], streak: 0, last: '' }, best: 0, tut: 0, mseed: 1 };
    let d = {}; try { d = JSON.parse(localStorage.getItem(KEY)) || {}; } catch { /* storage unavailable: play on without it */ }
    this.d = { ...base, ...d, set: { ...base.set, ...d.set }, daily: { ...base.daily, ...d.daily } }; for (const u of UPS) this.d.up[u.id] ??= 0; this.fill(); this.award();
  }
  write() { try { localStorage.setItem(KEY, JSON.stringify(this.d)); } catch { /* ignore */ } }
  wipe() { try { localStorage.removeItem(KEY); } catch { /* ignore */ } }
  get rank() { let k = 0; while (this.d.xp >= xpFor(k + 1)) k++; return k; }
  get stars() { return Object.values(this.d.lv).reduce((a, l) => a + (l.st[0] + l.st[1] + l.st[2]), 0); }
  get nextLevel() { let i = 0; while (i < LEVELS.length - 1 && this.d.lv[i]?.st[0]) i++; return i; }
  unlocked(i) { return i === 0 || !!this.d.lv[i - 1]?.st[0]; }
  stat(k, n = 1) { this.d.stats[k] = (this.d.stats[k] || 0) + n; }
  fill() { while (this.d.mis.length < 3) { const used = this.d.mis.map(m => m.k); let p; do { this.d.mseed = (this.d.mseed * 16807 + 7) % 2147483647; p = POOL[this.d.mseed % POOL.length]; } while (used.includes(p[0])); const t = Math.min(2, Math.floor(this.stars / 22)); this.d.mis.push({ k: p[0], n: p[2][t], from: this.d.stats[p[0]] || 0, pay: [100, 170, 260][t] }); } }
  mText(m) { return POOL.find(p => p[0] === m.k)[1].replace('{n}', m.n); }
  mProg(m) { return Math.min(m.n, Math.floor((this.d.stats[m.k] || 0) - m.from)); }
  claim(i) { const m = this.d.mis[i]; if (!m || this.mProg(m) < m.n) return 0; this.d.coins += m.pay; this.d.mis.splice(i, 1); this.fill(); this.write(); return m.pay; }
  get ready() { return this.d.mis.filter(m => this.mProg(m) >= m.n).length; }
  get prizes() { return TROPHIES.some(t => this.trophyReady(t)) || this.chestReady; }
  get giftReady() { return this.d.daily.last !== day(); }
  gift() { if (!this.giftReady) return 0; const D = this.d.daily; D.streak = D.last === day(-1) ? D.streak + 1 : 1; D.last = day(); const n = GIFTS[(D.streak - 1) % 7]; this.d.coins += n; this.write(); return n; }
  /** The chicken being flown: its own look plus whatever hat was picked. */
  get look() { const s = SKINS.find(q => q.id === this.d.skin) || SKINS[0]; return this.d.hat === 'own' ? s : { ...s, hat: this.d.hat }; }
  perk(k) { return this.look.perk === k ? 1 : 0; }
  /** Hats on the rack: bought ones, plus the hats of owned chickens. */
  hasHat(id) { return id === 'own' || id === 'none' || this.d.hats.includes(id) || SKINS.some(s => s.hat === id && this.d.skins.includes(s.id)); }
  count(k) { const d = this.d; switch (k) { case 'levels': return Object.values(d.lv).filter(l => l.st[0]).length; case 'triples': return Object.values(d.lv).filter(l => l.st[0] && l.st[1] && l.st[2]).length; case 'golds': return Object.keys(d.gold).length; case 'forever': return d.best; case 'far': return Math.floor(d.far / 1000); case 'crowns': return Object.keys(d.crown).length; case 'stamps': return Object.keys(d.stamps).length; case 'golds12': return Object.values(d.school).filter(m => m >= 3).length; case 'birds': return d.skins.length; case 'hats': return d.hats.length; case 'bosses': return LEVELS.filter(l => l.kind === 'boss' && d.lv[l.i]?.st[0]).length; default: return Math.floor(d.stats[k] || 0); } }
  trophyReady(t) { return !this.d.troph[t.i] && this.count(t.k) >= t.n; }
  claimTrophy(i) { const t = TROPHIES[i]; if (!t || !this.trophyReady(t)) return 0; this.d.troph[i] = 1; this.d.coins += t.pay; this.write(); return t.pay; }
  get chestReady() { const c = CHESTS[this.d.chest]; return !!c && this.stars >= c[0]; }
  openChest() { if (!this.chestReady) return 0; const n = CHESTS[this.d.chest][1]; this.d.chest++; this.d.coins += n; this.write(); return n; }
  /** Chickens that are earned, never bought. */
  award() { const d = this.d, out = [], done = n => LEVELS.slice(0, n).every(l => d.lv[l.i]?.st[0]), ok = { king: done(ACT), emperor: done(LEVELS.length), ghost: this.stars >= 60, dragon: this.stars >= 120, golden: Object.keys(d.gold).length >= 40, globe: Object.keys(d.stamps).length >= 20, coach: this.count('golds12') >= 12, poet: this.count('words') >= 7, queen: Object.keys(d.crown).length >= 20 }; for (const k in ok) if (ok[k] && !d.skins.includes(k)) { d.skins.push(k); out.push(SKINS.find(s => s.id === k).name); } return out; }
  // --- buddies: golden eggs hatch them, flights raise them
  hasBud(b) { return Object.keys(this.d.gold).length >= b.need; }
  budLevel(id = this.d.bud) { const x = this.d.buds[id] || 0; return BUDXP.filter(n => x >= n).length; }
  /** Two losses in a row on a level bring some quiet help. */
  helps(D) { return !D.twist && D.i >= 0 && D.i < LEVELS.length && (this.d.fail[D.i] || 0) >= 2; }
  /** The reward that is closest: shown after every flight. */
  get nextUp() {
    const d = this.d, g = Object.keys(d.gold).length, out = [], put = (k, n, t) => k < n && out.push([k / n, t]); const shop = SKINS.filter(s => s.price > 0 && !d.skins.includes(s.id)).sort((a, b) => a.price - b.price), s = shop.filter(q => q.price <= d.coins).at(-1); if (s) return `${s.name} is yours for ${s.price.toLocaleString('en')} coins in the coop`;
    if (shop[0]) put(d.coins, shop[0].price, `${(shop[0].price - d.coins).toLocaleString('en')} more coins for ${shop[0].name}`); const c = CHESTS[d.chest], b = BUDDIES.find(q => !this.hasBud(q)); if (c) put(this.stars, c[0], `${c[0] - this.stars} more stars for the next star chest`); if (b) put(g, b.need, `${b.need - g} more golden egg${b.need - g > 1 ? 's' : ''} to hatch ${b.name}`);
    for (const t of TROPHIES) if (!d.troph[t.i]) put(this.count(t.k), t.n, `${Math.ceil(t.n - this.count(t.k)).toLocaleString('en')} to go for the ${t.name} trophy`); return out.sort((a, b) => b[0] - a[0])[0]?.[1] || ''; }
  /** The word of the day: five letters scattered over today's flights. */
  get word() { const t = new Date(), D = this.d.word; if (D.day !== day()) { D.day = day(); D.got = []; } return { w: WORDS[(t.getFullYear() * 400 + t.getMonth() * 32 + t.getDate()) * 7 % WORDS.length], got: D.got, done: D.got.length >= 5, streak: D.last === day() || D.last === day(-1) ? D.streak : 0 }; }
  wordPay(s) { return 150 + 50 * Math.min(6, s); }
  letter(i) { const w = this.word, D = this.d.word; let prize = 0; if (!D.got.includes(i)) D.got.push(i); if (D.got.length === 5 && D.last !== day()) { D.streak = D.last === day(-1) ? D.streak + 1 : 1; D.last = day(); prize = this.wordPay(D.streak - 1); this.d.coins += prize; this.stat('words'); this.award(); } this.write(); return { ...w, got: D.got, prize }; }
  /** What a mystery egg can still contain: always something you do not have. */
  get pool() { const d = this.d; return [...SKINS.filter(s => s.price > 0 && s.price <= 2500 && !d.skins.includes(s.id)).map(o => ({ t: 'skin', o })), ...HATLIST.filter(h => !this.hasHat(h.id)).map(o => ({ t: 'hat', o })), ...TRAILS.filter(t => t.price <= 2000 && !d.trails.includes(t.id)).map(o => ({ t: 'trail', o }))]; }
  hatch() { const P = this.pool, d = this.d; if (!P.length || d.coins < EGGCOST) return null; d.coins -= EGGCOST; const q = P[Math.floor(Math.random() * P.length)]; (q.t === 'skin' ? d.skins : q.t === 'hat' ? d.hats : d.trails).push(q.o.id); this.write(); return q; }
  /** One known level a day with one rule changed. */
  get twist() { const t = new Date(), r = RNG(t.getFullYear() * 400 + t.getMonth() * 32 + t.getDate()); r(); const done = LEVELS.filter(l => l.i > 1 && this.d.lv[l.i]?.st[0]), D = done.length ? done[Math.floor(r() * done.length)] : LEVELS[1], u = r(), fit = TWISTS.filter(q => !(q.gate && !['race', 'stunt', 'harvest'].includes(D.kind)) && !(q.id === 'night' && D.land > 5)), w = fit[Math.floor(u * fit.length)]; return { ...D, twist: w, haz: D.haz * (w.haz || 1), gateR: D.gateR * (w.gate || 1) }; }
  get twistReady() { return this.d.twist !== day(); }
  /** Bank a finished flight. Returns what the results screen should celebrate. */
  bank(G, win) {
    const d = this.d, D = G.def, r0 = this.rank, x0 = d.xp, journey = D.kind === 'journey', school = D.kind === 'school', endless = D.kind === 'endless' || journey, H = G.halfUsed && G.half ? G.half.o : {} /* the first half was paid out already */, v1 = k => (G[k] || 0) - (H[k] || 0), goalN = v1('goalN'); for (const [k, v] of [['items', v1('got')], ['trios', v1('trios')], ['gates', v1('gatesHit')], ['virages', v1('virages')], ['nears', v1('nears')], ['skim', v1('skimAll')], ['loops', v1('loops')], ['rolls', v1('rolls')], ['rushes', G.rushes || 0], ['therm', v1('thermT')], ['swoops', v1('swoops')], ['tumbles', v1('tumbles')], ['form', v1('form')], ['routes', v1('routes')], ['walls', v1('wallsGot')], ['caught', G.caught || 0], ['sweeps', G.sweeps || 0], ...(journey ? [['km', G.dist / 1000], ['jgoals', G.goalsDone]] : []), ...({ eggs: [['foxes', goalN]], rescue: [['chicks', goalN]], chase: [['bonks', goalN]], boss: [['bonks', goalN]], duel: [['duels', win ? 1 : 0]] }[D.kind] || [])]) this.stat(k, v); G.rushes = G.caught = G.sweeps = 0;
    const sc = Math.min(v1('score'), 36000) + Math.max(0, v1('score') - 36000) * (journey ? 0.05 : 0.2); /* huge combos still pay, but do not skip ranks */
    let coins = Math.round(v1('got') * 0.7 + v1('trios') * 4 + v1('virages') * 4 + v1('bonus') + sc / 250), xp = Math.round(sc / 12), st = [0, 0, 0], fresh = [0, 0, 0], best = false, fast = 0, twist = 0, medalN = 0, crown = false; const extra = [];
    if (school) { const m = medalN = medal(D.lesson, SCHOOL[D.lesson].get(G)), o = d.school[D.lesson] || 0; if (m > o) { d.school[D.lesson] = m; best = true; coins += [0, 60, 150, 300][m] - [0, 60, 150, 300][o]; } } else if (D.twist) { this.stat('flights', win ? 1 : 0); if (!win) { coins = Math.round(coins * 0.5); xp = Math.round(xp * 0.5); } else if (D.twist.id === CROWN.id) { crown = !d.crown[D.i]; d.crown[D.i] = 1; coins += crown ? 150 + D.land * 10 : 0; } else if (this.twistReady) { this.d.twist = day(); this.stat('twists'); twist = 250 + D.land * 15; coins += twist; } } else if (win && !endless) { this.stat('flights'); st = [1, G.score >= D.par ? 1 : 0, G.third() ? 1 : 0]; const o = d.lv[D.i] || { st: [0, 0, 0], sc: 0 }; fresh = st.map((v, i) => (v && !o.st[i] ? 1 : 0)); coins += fresh[0] * 60 + fresh[1] * 40 + fresh[2] * 60; best = G.score > o.sc; d.lv[D.i] = { st: o.st.map((v, i) => v | st[i]), sc: Math.max(o.sc, G.score) }; if (D.kind === 'race' && G.rec && !G.halfUsed) { const g = d.ghost[D.i], t = +G.t.toFixed(2); if (!g || t < g.t) { fast = g ? g.t - t : 0; d.ghost[D.i] = { t, p: G.rec.slice() }; } } } else if (!endless) { coins = Math.round(coins * 0.5); xp = Math.round(xp * 0.5); }
    if (journey) { best = G.dist > d.far; d.far = Math.max(d.far, Math.round(G.dist)); coins += G.goalsDone * 15; d.run = null; } else if (endless) { best = G.score > d.best; d.best = Math.max(d.best, G.score); }
    let gold = false; if (G.goldGot && !D.twist && !d.gold[D.i] && win) { d.gold[D.i] = 1; gold = true; coins += 100; }
    coins = Math.round(coins * (1 + d.up.purse * 0.06 + this.perk('coin') * 0.15)); xp = Math.round(xp * (1 + this.perk('xp') * 0.2));
    const buddy = BUDDIES.find(b => b.id === d.bud), b0 = this.budLevel(); if (win && !school || journey && G.lands > 2) { d.buds[d.bud] = (d.buds[d.bud] || 0) + 1; if (this.budLevel() > b0) extra.push(`${buddy.name} grew to level ${this.budLevel()}`); } if (gold) { const n = Object.keys(d.gold).length, b = BUDDIES.find(q => q.need === n); if (b) extra.push(`${b.name} hatched! Meet your new buddy in the coop`); }
    if (D.i >= 0 && D.i < LEVELS.length && !D.twist) { if (win) delete d.fail[D.i]; else d.fail[D.i] = (d.fail[D.i] || 0) + 1; }
    d.xp += xp; const up = this.rank - r0; if (up > 0) coins += up * (80 + this.rank * 20); d.coins += coins;
    const news = this.award(); this.write(); return { win, coins, xp, x0, st, fresh, best, gold, medal: medalN, up, news, extra, next: this.nextUp, fast, twist, crown, score: G.score };
  }
}
