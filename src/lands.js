// The first ten lands (the next ten are in lands2.js): palettes, terrain shape, scenery, weather, hazard and music for each.
import { smooth, lerp, hash2 } from './util.js';
import { LANDS2, RAW2 } from './lands2.js';
const sm = smooth;
// ground(h, slope, n, r, x, z) returns the turf colour. r is per-cell random, n is broad noise.
export const LANDS = [
  { id: 'farm', name: 'Sunny Acres', item: 'corn', itemName: 'corn', tints: [0xffd21f, 0xff5d3a, 0xb06bff], sky: 0x3f9df0, hor: 0xcfeaf5, hill: 0x5f9a5a, amb: 0x9fb6cc, gnd: 0x5c6a4a, sunC: 0xffedc0, sunI: 0.62, sun: [0.55, 0.75, 0.35], accent: 0xe8453c,
    sea: [0x2f8fd0, 0x4fb4e6, 0xeafaff], side: 0x9a6a3e, step: 2, wind: [2, 0, 1], gust: 0.4,
    h: (x, z, N) => 9 + 26 * sm(0.35, 0.8, N.fbm(x * 0.0032, z * 0.0032, 3)) + 5 * N(x * 0.013, z * 0.013) - 15 * sm(0.62, 0.8, N(x * 0.004 + 50, z * 0.004)),
    ground: (h, s, n, r, x, z) => { if (h < 3) return 0xe6d59a; const fx = Math.floor((x + 2000) / 84), fz = Math.floor((z + 2000) / 66), k = hash2(fx, fz, 5); if (s < 3 && k < 0.42 && h < 26) { const row = Math.floor((x + 2000) / 6) % 2; return k < 0.14 ? (row ? 0xe8c04a : 0xd8ab38) : k < 0.28 ? (row ? 0x8fcf4f : 0x7cbc42) : (row ? 0xb87f4a : 0xa56e3d); } return n > 0.55 ? 0x86c84c : 0x74b944; },
    props: [['oak', 0.34, 4, 60], ['maple', 0.08, 4, 60], ['barn', 0.022, 5, 24], ['silo', 0.022, 5, 24], ['mill', 0.02, 8, 40], ['hay', 0.1, 4, 26], ['pumpkin', 0.06, 4, 26], ['tuft', 0.2, 4, 40, 1], ['flower', 0.1, 4, 40, 1], ['flowerY', 0.1, 4, 40, 1]],
    float: 'balloon', haz: ['hawk', 'orbit'], music: { root: 60, scale: [0, 2, 4, 5, 7, 9, 11], bpm: 122, prog: [0, 3, 4, 0], wave: 'square' } },
  { id: 'isles', name: 'Coconut Isles', item: 'shell', itemName: 'shells', tints: [0xff8fb0, 0x5fe0d0, 0xffc14a], sky: 0x1f86e8, hor: 0xbdf0f2, hill: 0x4fa0a8, amb: 0xa4c8d8, gnd: 0x7a8a78, sunC: 0xfff2cc, sunI: 0.62, sun: [-0.4, 0.8, 0.45], accent: 0x16b8b0,
    sea: [0x1aa3c9, 0x3fd0da, 0xf2ffff], side: 0xc9a86a, step: 2, wind: [4, 0, -2], gust: 0.7,
    h: (x, z, N) => { const m = N.fbm(x * 0.0042, z * 0.0042, 3); return -12 + 70 * sm(0.46, 0.86, m) + 14 * sm(0.44, 0.52, m) + 16 * sm(0.6, 0.8, N.ridge(x * 0.009, z * 0.009, 2)) * sm(0.55, 0.7, m); },
    ground: (h, s, n) => h < 5 ? 0xf5e3a6 : h < 8 ? 0xe9d28c : n > 0.5 ? 0x55bf58 : 0x45ad50,
    props: [['palm', 0.5, 2, 30], ['bush', 0.18, 8, 60], ['hut', 0.04, 3, 14], ['rock', 0.07, 2, 60], ['tuft', 0.2, 8, 50, 1], ['ship', 0.05, -99, 0]],
    arch: 'rockarch', haz: ['cannonball', 'geyser'], music: { root: 62, scale: [0, 2, 4, 7, 9], bpm: 112, prog: [0, 2, 3, 2], wave: 'triangle' } },
  { id: 'candy', name: 'Sugar Canyon', item: 'candy', itemName: 'candies', tints: [0xff4d88, 0x3fd06a, 0x4a9dff], sky: 0x8f7bf5, hor: 0xffd6e8, hill: 0xe88ab8, amb: 0xd0b8d8, gnd: 0x9a7088, sunC: 0xfff0d8, sunI: 0.5, sun: [0.5, 0.7, -0.45], accent: 0xff5a9d,
    sea: [0xf0609e, 0xff8fbd, 0xfff4fa], side: 0xb5744f, strata: 0.34, step: 3, wind: [1, 0, 1], gust: 0.3, carve: { w: 38, floor: 0.22, wall: 34 },
    h: (x, z, N) => 16 + 34 * sm(0.3, 0.75, N.fbm(x * 0.004, z * 0.004, 3)) + 12 * Math.floor(3 * N(x * 0.008, z * 0.008)) / 2,
    ground: (h, s, n, r) => h < 6 ? 0xfff0d6 : h > 46 ? 0xfff6fb : r > 0.965 ? 0xff5a8a : r > 0.93 ? 0x5fd0ff : n > 0.52 ? 0xffb3d1 : 0xffc4dc,
    props: [['lolly', 0.2, 4, 90], ['lollyB', 0.16, 4, 90], ['cane', 0.18, 4, 90], ['gumdrop', 0.16, 4, 90], ['gumdropP', 0.16, 4, 90], ['cupcake', 0.06, 4, 90]],
    arch: 'donut', haz: ['gummy', 'bob'], music: { root: 65, scale: [0, 2, 4, 5, 7, 9, 11], bpm: 134, prog: [0, 5, 3, 4], wave: 'square' } },
  { id: 'sakura', name: 'Petal Valley', item: 'blossom', itemName: 'blossoms', tints: [0xff8fc0, 0xffffff, 0xff5570], sky: 0x6f9fe0, hor: 0xffe2d6, hill: 0x8a88b8, amb: 0xc0b4cc, gnd: 0x7a7060, sunC: 0xffdcb0, sunI: 0.6, sun: [-0.65, 0.5, 0.4], accent: 0xe0412f,
    sea: [0x4a90b8, 0x74b8d0, 0xfff0f6], side: 0x8a7a6a, step: 4, wind: [3, 0, 3], gust: 0.8, petals: 0xffb0d0,
    h: (x, z, N) => 6 + 92 * Math.pow(sm(0.28, 0.9, N.fbm(x * 0.0034, z * 0.0034, 4)), 1.5) + 5 * N(x * 0.02, z * 0.02),
    ground: (h, s, n, r) => h < 5 ? 0xe2d6b4 : h > 62 ? 0xe9e6ee : r > 0.86 ? 0xf5b4cc : n > 0.5 ? 0x7fb85a : 0x6fa850,
    props: [['sakura', 0.36, 4, 60], ['sakuraW', 0.14, 4, 70], ['bamboo', 0.14, 4, 40], ['pagoda', 0.025, 6, 50], ['rock', 0.05, 4, 90], ['tuft', 0.12, 4, 50, 1], ['flower', 0.12, 4, 50, 1]],
    arch: 'torii', float: 'lantern', haz: ['oni', 'bob'], music: { root: 62, scale: [0, 2, 3, 7, 8], bpm: 104, prog: [0, 3, 4, 0], wave: 'triangle' } },
  { id: 'desert', name: 'Pharaoh Sands', item: 'scarab', itemName: 'scarabs', tints: [0x2fd0c0, 0xff7a3d, 0x4f7dff], sky: 0x2f86cf, hor: 0xffe3ae, hill: 0xc98a58, amb: 0xc0ac98, gnd: 0x94704a, sunC: 0xffe0a0, sunI: 0.66, sun: [0.7, 0.55, 0.2], accent: 0x1fa8a0,
    sea: [0x2a9aa8, 0x4fc4bc, 0xf4fff2], side: 0xc8814a, strata: 0.3, step: 3, wind: [6, 0, 0], gust: 1.2, carve: { w: 42, floor: 0.2, wall: 26 },
    h: (x, z, N) => { const mesa = sm(0.52, 0.58, N.fbm(x * 0.0036, z * 0.0036, 2)); return 7 + 9 * Math.pow(N.ridge(x * 0.005, z * 0.009, 2), 2) + 46 * mesa + 10 * mesa * Math.floor(3 * N(x * 0.01, z * 0.01)) / 2; },
    ground: (h, s, n) => h < 3.5 ? 0x9ac05a : h > 40 ? 0xe0a25e : n > 0.5 ? 0xf0cf86 : 0xe9c274,
    props: [['cactus', 0.3, 5, 90], ['rock', 0.2, 5, 90], ['bone', 0.08, 5, 40], ['obelisk', 0.07, 5, 40], ['pyramid', 0.018, 5, 26], ['palm', 0.12, 2, 9]],
    arch: 'temple', haz: ['vulture', 'orbit'], music: { root: 64, scale: [0, 1, 4, 5, 7, 8, 10], bpm: 116, prog: [0, 1, 0, 4], wave: 'sawtooth' } },
  { id: 'frost', name: 'Frostfeather Peaks', item: 'flake', itemName: 'snowflakes', tints: [0x7fdcff, 0xffffff, 0xc79bff], sky: 0x2a4fa8, hor: 0xc4e4f6, hill: 0x4f6fa8, amb: 0xa9c0ea, gnd: 0x7686ac, sunC: 0xffe6d6, sunI: 0.72, sun: [-0.5, 0.6, -0.5], night: 0.2, fx: 1, accent: 0x4fb0f0,
    sea: [0x5aa8d8, 0x9ad8f4, 0xffffff], side: 0x8494b4, step: 3, wind: [-5, 0, 4], gust: 1.5, petals: 0xffffff,
    h: (x, z, N) => 5 + 150 * Math.pow(N.ridge(x * 0.0028, z * 0.0028, 4), 3) + 8 * N(x * 0.02, z * 0.02),
    ground: (h, s, n, r) => s > 14 ? 0x9aa8c0 : r > 0.9 ? 0xd4e6f8 : 0xf0f7ff,
    props: [['pine', 0.44, 4, 80], ['pineG', 0.18, 4, 50], ['icespike', 0.12, 4, 120], ['igloo', 0.03, 4, 30], ['snowman', 0.04, 4, 40], ['rock', 0.06, 4, 120]],
    arch: 'icearch', haz: ['snowball', 'geyser'], music: { root: 67, scale: [0, 2, 3, 5, 7, 9, 10], bpm: 108, prog: [0, 5, 3, 4], wave: 'triangle' } },
  { id: 'shroom', name: 'Glowcap Hollow', item: 'shroom', itemName: 'glowcaps', tints: [0xff5a8a, 0x4fd8ff, 0xb8f04a], sky: 0x101a48, hor: 0x2f7a80, hill: 0x1c4a68, amb: 0x6a90b0, gnd: 0x3a4a70, sunC: 0xa8d8ff, sunI: 0.42, sun: [0.4, 0.6, 0.6], night: 0.9, vis: 540, accent: 0x9a4df0,
    sea: [0x1a5a70, 0x2a9a90, 0xa0ffe0], glow: 0.7, side: 0x4a3a58, step: 2, wind: [1, 0, -1], gust: 0.3, petals: 0x9ff5d0,
    h: (x, z, N) => 6 + 44 * sm(0.36, 0.82, N.fbm(x * 0.0042, z * 0.0042, 4)) + 8 * Math.floor(4 * N(x * 0.012, z * 0.012)) / 3 - 12 * sm(0.58, 0.72, N(x * 0.006 + 9, z * 0.006)),
    ground: (h, s, n, r) => h < 4 ? 0x5a6a6a : r > 0.94 ? 0x7af0c0 : n > 0.5 ? 0x3f8a78 : 0x357868,
    props: [['mushR', 0.22, 4, 60], ['mushB', 0.13, 4, 50], ['mushP', 0.24, 4, 60], ['log', 0.05, 4, 40], ['fern', 0.36, 4, 60, 1]],
    arch: 'mushgate', float: 'wisp', haz: ['moth', 'orbit'], music: { root: 57, scale: [0, 2, 3, 5, 7, 8, 10], bpm: 98, prog: [0, 5, 2, 4], wave: 'triangle' } },
  { id: 'volcano', name: 'Drumstick Volcano', item: 'ember', itemName: 'embers', tints: [0xff5a1f, 0xffc83d, 0xff3d7a], sky: 0x3a1640, hor: 0xf07848, hill: 0x5a2030, amb: 0xb890a0, gnd: 0xc06040, sunC: 0xffc490, sunI: 0.85, sun: [0.3, 0.7, -0.6], night: 0.25, vis: 560, accent: 0xf0501f,
    sea: [0xd8380f, 0xff7a1f, 0xffe27a], glow: 1, seaSpd: 0.45, side: 0x6a4a58, strata: 0.3, step: 3, wind: [0, 0, 3], gust: 1.2, petals: 0xffa04a, carve: { w: 42, floor: 0.12, wall: 22 },
    h: (x, z, N) => { const r = Math.hypot(x, z), c = r < 60 ? 110 : 190 * Math.exp(-r / 170); return 4 + c + 52 * sm(0.4, 0.8, N.ridge(x * 0.005, z * 0.005, 3)); },
    ground: (h, s, n, r) => h < 6 ? 0x6a3030 : h > 90 ? 0x8a6a70 : r > 0.95 ? 0xe0562a : n > 0.5 ? 0x7a6474 : 0x6a5666,
    props: [['spire', 0.3, 4, 90], ['deadtree', 0.3, 4, 60], ['crystal', 0.24, 4, 90], ['rock', 0.14, 4, 90]],
    arch: 'lavaarch', haz: ['fireball', 'geyser'], music: { root: 57, scale: [0, 1, 3, 5, 7, 8, 10], bpm: 138, prog: [0, 1, 5, 4], wave: 'sawtooth' } },
  { id: 'neon', name: 'Neon Nugget City', item: 'battery', itemName: 'batteries', tints: [0x2de2ff, 0xff3da6, 0xffe14a], sky: 0x0c0a2c, hor: 0x5a2a80, hill: 0x2a2468, amb: 0x7a80c8, gnd: 0x6a4090, sunC: 0xc0a8ff, sunI: 0.36, sun: [-0.4, 0.7, 0.3], night: 1, vis: 600, accent: 0xff3da6,
    sea: [0x14103c, 0x2a1f6a, 0x2de2ff], glow: 0.6, side: 0x35335e, step: 2, wind: [2, 0, 0], gust: 0.5,
    h: (x, z, N) => 6 + 2 * Math.floor(4 * N(x * 0.006, z * 0.006)) - 14 * sm(0.68, 0.74, N(x * 0.004 + 77, z * 0.004)),
    ground: (h, s, n, r, x, z) => { const a = ((x % 48) + 48) % 48, b = ((z % 48) + 48) % 48; if (a < 6 || b < 6) return (a < 6 && Math.floor(z / 6) % 3 === 0) || (b < 6 && Math.floor(x / 6) % 3 === 0) ? 0xffd23b : 0x2b2b4c; return n > 0.55 ? 0x2f6a5a : 0x46447a; },
    props: [['towerA', 0.24, 4, 90], ['towerB', 0.18, 4, 90], ['towerC', 0.22, 4, 90], ['towerD', 0.12, 4, 90], ['lamp', 0.24, 4, 90]],
    arch: 'holo', haz: ['drone', 'bob'], music: { root: 57, scale: [0, 2, 3, 5, 7, 8, 10], bpm: 128, prog: [0, 5, 2, 6], wave: 'sawtooth' } },
  { id: 'cosmos', name: 'The Milky Whey', item: 'star', itemName: 'stars', tints: [0xffe14a, 0x6fe8ff, 0xff8be0], sky: 0x0a0624, hor: 0x5a3a98, hill: 0x3a2470, amb: 0x9088d0, gnd: 0x604a90, sunC: 0xffe8ff, sunI: 0.44, sun: [0.5, 0.6, 0.5], night: 1, fx: 2, vis: 680, accent: 0xffc629,
    sea: [0x2a1a68, 0x5a3ab0, 0xe0b0ff], glow: 0.7, seaSpd: 0.6, side: 0x5a4884, strata: 0.24, step: 3, wind: [0, 0, 0], gust: 0.2, petals: 0xc8b0ff,
    h: (x, z, N) => { const m = N.fbm(x * 0.004, z * 0.004, 3), c = N(x * 0.012, z * 0.012); return -10 + 84 * sm(0.4, 0.85, m) - 16 * sm(0.7, 0.8, c) + 6 * sm(0.62, 0.7, c); },
    ground: (h, s, n, r) => r > 0.95 ? 0xffd0ff : h > 44 ? 0xc8b4f0 : n > 0.5 ? 0x9a84d0 : 0x8a74c0,
    props: [['starcrys', 0.42, 3, 90], ['rock', 0.2, 3, 90], ['dome', 0.08, 4, 50]],
    arch: 'portal', float: 'asteroid', float2: 'planet', haz: ['meteor', 'orbit'], music: { root: 60, scale: [0, 2, 4, 6, 7, 9, 11], bpm: 118, prog: [0, 1, 4, 0], wave: 'square' } },
  ...LANDS2,
];

// kind: harvest | race | rescue | eggs | chase | stunt | duel | boss.  third: the challenge for star three.
const T = (name, kind, third, n) => ({ name, kind, third, n });
const RAW = [
  T('First Flutter', 'harvest', ['trio', 2]), T('Barnstormer', 'race', ['virage', 1]), T('Lost Chicks', 'rescue', ['clean']),
  T('Shell Shuffle', 'harvest', ['trio', 4]), T('Fox on the Beach', 'eggs', ['clean']), T('Lagoon Slalom', 'race', ['virage', 3]),
  T('Sweet Tooth', 'harvest', ['trio', 5]), T('Licorice Bends', 'race', ['clean']), T('The Candy Crow', 'chase', ['time', 0.5]),
  T('Hanami Drift', 'harvest', ['near', 3]), T('Temple Chicks', 'rescue', ['clean']), T('Thousand Gates', 'race', ['virage', 4]),
  T('Scarab Rush', 'harvest', ['trio', 6]), T('Tomb Raid Fox', 'eggs', ['time', 0.35]), T('Sandstorm Thief', 'chase', ['clean']),
  T('Snow Business', 'harvest', ['virage', 3]), T('Avalanche Alley', 'race', ['clean']), T('Cold Little Feet', 'rescue', ['time', 0.35]),
  T('Spore Score', 'harvest', ['trio', 7]), T('Foxglove Fields', 'eggs', ['clean']), T('Moonlit Bandit', 'chase', ['time', 0.5]),
  T('Hot Wings', 'harvest', ['near', 5]), T('Magma Virage', 'race', ['virage', 6]), T('Out of the Frying Pan', 'rescue', ['clean']),
  T('Power Hour', 'harvest', ['trio', 8]), T('Downtown Foxes', 'eggs', ['clean']), T('Midnight Express', 'race', ['virage', 6]),
  T('Stardust Supper', 'harvest', ['trio', 9]), T('Chicks in Space', 'rescue', ['clean']), T('The Crow King', 'chase', ['clean']),
];
export const ACT = 30; // levels per journey
/** What makes each level its own: see ideas.js. New ideas come alone, later ones in pairs. */
const IDEA = 'bubbles|wall|bounce|order|runaway|sway|bounce|route|bubbles|tail|route|pulse|roller|wall|fog|order|roller|therm|bounce|fog|runaway|therm|roller|wall|order|route|sway|bubbles|runaway|wall|tail bubbles|sway wall|route|order runaway|fog bounce|bounce roller|bubbles order|sway|runaway route|fog bubbles|roller|bubbles|bounce wall|wall|bounce runaway|order|roller bubbles|route|pulse order|therm bounce|pulse|runaway route|roller|bubbles|sway bubbles|wall|route bubbles|storm order|storm route|storm wall'.split('|').map(q => q.split(' ')), AIR = ['tail', 'fog', 'therm', 'storm'];
export const LEVELS = [...RAW, ...RAW2].map((r, i) => {
  // the second journey starts a little easier than the first one ended, then goes past it
  const t = i < ACT ? i / 29 : lerp(0.5, 1.1, (i - ACT) / 29), e = t * 29, kind = r.kind, closed = kind === 'chase' || kind === 'boss' || kind === 'stunt';
  const [p0, p1] = { harvest: [10, 1.2], race: [8, 0.42], rescue: [13, 0.6], eggs: [11, 0.75], chase: [22, 0.7], stunt: [14, 0.45], duel: [20, 0.5], boss: [34, 0.7] }[kind], n = 4 + Math.round(t * 5);
  return { ...r, i, par: Math.round((p0 + p1 * e) * 2) * 500, land: Math.floor(i / 3), seed: 1009 + i * 97, closed, t,
    len: closed ? 0 : Math.round(lerp(1350, 3000, t) + (kind === 'race' ? 150 : 0)), curvy: Math.min(kind === 'race' ? 0.82 : 1, 0.3 + 0.7 * t), gateR: lerp(10.5, kind === 'race' ? 8.4 : 7, Math.min(1, t)),
    ideas: IDEA[i].includes('order') ? ['order', ...IDEA[i].filter(q => q !== 'order')] : IDEA[i], therm: IDEA[i].includes('therm') ? 3 : 0, day: [0, 0.09, 0.2][i % 3], sky: IDEA[i].find(q => AIR.includes(q)) || (i % 9 === 4 && kind !== 'race' && kind !== 'duel' && ![4, 7, 8, 9, 14, 18].includes(Math.floor(i / 3)) ? 'rain' : 'clear'), haz: i < 2 ? 0 : Math.round(lerp(2, 14, t) * (kind === 'race' ? 0.75 : kind === 'chase' ? 0.6 : 1)), goal: { harvest: Math.round(lerp(30, 105, t)), rescue: n, eggs: n, chase: 3 + Math.round(t * 3), stunt: Math.round(lerp(20, 60, t)), boss: 3 + Math.round(t * 3) }[kind] || 0 };
});
export const KIND = {
  harvest: { name: 'Harvest', goal: (l, L) => l.ideas?.includes('order') ? `Fill the colour order of ${L.itemName}, then land in the nest` : `Collect ${l.goal} ${L.itemName}, then land in the nest`, tip: 'Grab the treats, then land in the nest' },
  race: { name: 'Ring race', goal: () => 'Fly the gates before time runs out', tip: 'Hit every gate for more time' },
  rescue: { name: 'Rescue', goal: l => `Find ${l.goal} lost chicks and bring them home`, tip: 'Follow the light beams to the chicks' },
  eggs: { name: 'Egg drop', goal: l => `Bomb ${l.goal} foxes with eggs, then land`, tip: 'Drop eggs when the marker covers a fox' },
  chase: { name: 'Thief chase', goal: l => `Ram the thief ${l.goal} times`, tip: 'Catch the thief and ram it' },
  stunt: { name: 'Air show', goal: l => `Earn ${l.goal} style points with varied tricks, then land`, tip: 'Mix your tricks. Repeats earn no style' },
  duel: { name: 'Rooster duel', goal: () => 'Reach the nest before your rival', tip: 'Beat the rooster to the nest. Bump him!' },
  boss: { name: 'Boss', goal: l => `Crack the shield, then ram the boss. ${l.goal} hits to win`, tip: 'Gates and trios crack the shield' },
  free: { name: 'Free flight', goal: () => 'No timer, no hazards. Just fly.', tip: 'Fly as long as you like. Pause to stop' },
  journey: { name: 'Unlimited Journey', goal: () => 'No clock. Fly from land to land for as long as your hearts last', tip: 'Fly the gates to open a portal' },
  school: { name: 'Flight school', goal: () => 'Practise one skill and win a medal', tip: '' },
  endless: { name: 'Forever Flight', goal: () => 'Every gate buys time. How long can you last?', tip: 'Each gate buys time' },
};
export const THIRD = { trio: n => `Match ${n} trios`, virage: n => `${n} perfect virage${n > 1 ? 's' : ''}`, clean: () => 'Finish without a crash', time: f => `Finish with ${Math.round(f * 100)}% time left`, near: n => `${n} near misses`, loops: n => `Fly ${n} loops`, lead: n => `Win by ${n} metres` };
/** Crown runs: the harder second helping of a level with all three stars. */
export const CROWN = { id: 'crown', name: 'Crown run', desc: 'Two hearts, tighter gates, more hazards and less time.', hp: 2, time: 0.9 };
/** Rules for the daily twist: a level you know, with one thing changed. */
export const TWISTS = [
  { id: 'glass', name: 'Glass chicken', desc: 'One heart. Fly carefully.', hp: 1 }, { id: 'gale', name: 'Wild winds', desc: 'The wind has opinions today.', gust: 3 }, { id: 'swarm', name: 'Rush hour', desc: 'Twice the hazards in the air.', haz: 2 },
  { id: 'needle', name: 'Needle eye', desc: 'Every gate is a third smaller.', gate: 0.68 }, { id: 'hurry', name: 'Late for dinner', desc: 'A quarter less time.', time: 0.75 }, { id: 'night', name: 'Lights out', desc: 'The same land, after dark.', night: 1 }, { id: 'turbo', name: 'Too much coffee', desc: 'You fly faster. All the time.', fast: 6 },
];
