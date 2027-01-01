// Every model in the game, described as boxes: [x, yBottom, z, w, h, d, colour, glow, rotation].
import * as THREE from 'three';
import { boxGeo, modelMat } from './gfx.js';
import { mixHex, TAU } from './util.js';
import { HATS2, BACK, ITEMS2, POWER2, PROPS2, HAZ2 } from './models2.js';

const mirror = b => [...b, ...b.map(q => { const c = [...q]; c[0] = -c[0]; if (c[8]) c[8] = [c[8][0], -c[8][1], -c[8][2]]; return c; })];

// ---------------------------------------------------------------- chickens
const HATS = {
  none: [],
  pirate: [[0, 0.62, 0, 1.0, 0.14, 0.7, 0x2b2338], [0, 0.74, 0, 0.7, 0.26, 0.5, 0x2b2338], [0, 0.8, 0.27, 0.2, 0.16, 0.04, 0xf4f0e2]],
  ninja: [[0, 0.3, 0, 0.72, 0.17, 0.72, 0xd6293e], [0.1, 0.28, -0.55, 0.12, 0.1, 0.5, 0xd6293e, 0, [0.3, 0.2, 0]], [-0.12, 0.2, -0.5, 0.12, 0.1, 0.45, 0xb81f33, 0, [-0.1, -0.2, 0]]],
  space: [[0, -0.06, -0.12, 0.98, 0.94, 0.72, 0xe9eef7], [0, 0.8, 0.05, 0.9, 0.12, 0.9, 0xe9eef7], [0.47, 0, 0.2, 0.08, 0.8, 0.14, 0xffa41c], [-0.47, 0, 0.2, 0.08, 0.8, 0.14, 0xffa41c], [0.3, 0.9, -0.2, 0.06, 0.4, 0.06, 0x8b93a7], [0.3, 1.25, -0.2, 0.14, 0.14, 0.14, 0xff3355, 1]],
  king: [[0, 0.62, 0, 0.66, 0.2, 0.66, 0xffc629], [0.27, 0.8, 0.27, 0.12, 0.2, 0.12, 0xffc629], [-0.27, 0.8, 0.27, 0.12, 0.2, 0.12, 0xffc629], [0.27, 0.8, -0.27, 0.12, 0.2, 0.12, 0xffc629], [-0.27, 0.8, -0.27, 0.12, 0.2, 0.12, 0xffc629], [0, 0.68, 0.34, 0.14, 0.12, 0.04, 0xe8264c, 0.8]],
  aviator: [[0, 0.36, -0.05, 0.74, 0.34, 0.72, 0x7a4a28], [0.36, 0.02, -0.05, 0.08, 0.4, 0.4, 0x7a4a28], [-0.36, 0.02, -0.05, 0.08, 0.4, 0.4, 0x7a4a28], [0.17, 0.44, 0.34, 0.28, 0.2, 0.08, 0x7fe0ff, 0.7], [-0.17, 0.44, 0.34, 0.28, 0.2, 0.08, 0x7fe0ff, 0.7], [0, -0.3, -0.05, 0.8, 0.22, 0.8, 0xe23b3b], [0.18, -0.35, -0.7, 0.2, 0.14, 0.9, 0xe23b3b, 0, [0.2, 0.2, 0]]],
  wizard: [[0, 0.6, 0, 1.15, 0.1, 1.15, 0x5a35b5], [0, 0.7, 0, 0.7, 0.3, 0.7, 0x5a35b5], [0, 1.0, -0.04, 0.48, 0.3, 0.48, 0x6b43cc], [0, 1.3, -0.12, 0.26, 0.3, 0.26, 0x6b43cc], [0.1, 0.8, 0.36, 0.16, 0.16, 0.04, 0xffd84a, 1]],
  flame: [[0, 0.6, 0.1, 0.18, 0.5, 0.2, 0xff6a13, 1], [0, 0.6, -0.12, 0.18, 0.75, 0.2, 0xffb52e, 1], [0, 0.6, -0.34, 0.16, 0.5, 0.2, 0xff6a13, 1], [0, 0.4, -0.5, 0.14, 0.4, 0.2, 0xff3d13, 1]],
  robot: [[0, 0.6, 0, 0.1, 0.4, 0.1, 0x8890a0], [0, 0.98, 0, 0.2, 0.2, 0.2, 0xff3355, 1], [0.38, 0.1, 0, 0.1, 0.24, 0.24, 0x6a7284], [-0.38, 0.1, 0, 0.1, 0.24, 0.24, 0x6a7284]],
  duck: [[0, 0.6, 0, 0.6, 0.12, 0.2, 0xffd11f]],
  flower: [[0.26, 0.5, 0.2, 0.34, 0.34, 0.1, 0xff8fbe], [0.26, 0.6, 0.24, 0.14, 0.14, 0.1, 0xffe14a, 0.6], [-0.05, 0.62, 0.1, 0.2, 0.12, 0.2, 0x5fbf4a]],
  chef: [[0, 0.6, 0, 0.6, 0.3, 0.6, 0xffffff], [0, 0.85, 0, 0.86, 0.36, 0.86, 0xfafafa]],
  ...HATS2,
};
export const SKINS = [
  { id: 'classic', name: 'Pip', desc: 'Small wings. Big plans.', body: 0xfdfaf0, wing: 0xf1e8d2, tip: 0xd9c9a4, beak: 0xffa41c, comb: 0xe8303f, hat: 'none', price: 0 },
  { id: 'aviator', name: 'Ace', desc: 'Has a scarf, therefore a pilot.', body: 0xd98a4a, wing: 0xb8662e, tip: 0x7a3f1c, beak: 0xffb52e, comb: 0xd92c38, hat: 'aviator', perk: 'speed', price: 400 },
  { id: 'flower', name: 'Blossom', desc: 'Smells of spring and victory.', body: 0xffd9e6, wing: 0xffb8d0, tip: 0xf58fb4, beak: 0xffa41c, comb: 0xf0486f, hat: 'flower', perk: 'magnet', price: 600 },
  { id: 'pirate', name: 'Captain Cluck', desc: 'Arr-arr-a-doodle-doo.', body: 0x8c5a3c, wing: 0x6e4229, tip: 0x3d2318, beak: 0xffb52e, comb: 0xc92a33, hat: 'pirate', perk: 'coin', price: 900 },
  { id: 'duck', name: 'Definitely A Chicken', desc: 'Stop asking questions.', body: 0xffdf3d, wing: 0xffd01f, tip: 0xf2b400, beak: 0xff8a1c, comb: 0xffdf3d, hat: 'duck', perk: 'xp', price: 1200 },
  { id: 'chef', name: 'Chef Omelette', desc: 'It is complicated.', body: 0xf6efe2, wing: 0xe6dac4, tip: 0xc4b392, beak: 0xffa41c, comb: 0xe8303f, hat: 'chef', perk: 'trio', price: 1500 },
  { id: 'ninja', name: 'Silent Silkie', desc: 'You heard nothing.', body: 0x3a3650, wing: 0x2d2940, tip: 0x1e1b2e, beak: 0xffc44a, comb: 0x8f2440, hat: 'ninja', perk: 'turn', price: 1900 },
  { id: 'wizard', name: 'Merlaying', desc: 'A wizard is never eggless.', body: 0xcfc4ff, wing: 0xa995f0, tip: 0x7a62d6, beak: 0xffc44a, comb: 0xe85a9a, hat: 'wizard', perk: 'rush', price: 2400 },
  { id: 'robot', name: 'B-4K-B0K', desc: 'Runs on corn and logic.', body: 0xc6cedb, wing: 0x98a2b5, tip: 0x5ed8ff, beak: 0xffb52e, comb: 0xff4a5e, hat: 'robot', perk: 'lungs', price: 3000 },
  { id: 'space', name: 'Buzz Eggdrin', desc: 'One small flap for chicken.', body: 0xf4f7ff, wing: 0xdfe6f5, tip: 0xff8a2b, beak: 0xffa41c, comb: 0xe8303f, hat: 'space', perk: 'time', price: 3800 },
  { id: 'phoenix', name: 'Phoenix', desc: 'Extra crispy.', body: 0xff7a1f, wing: 0xff4d1a, tip: 0xffd23b, beak: 0xffe07a, comb: 0xffc21f, hat: 'flame', perk: 'heart', price: 5000 },
  { id: 'king', name: 'King Pip', desc: 'Awarded for all 30 levels.', body: 0xffe9a8, wing: 0xffd25e, tip: 0xe89a1f, beak: 0xff9a1c, comb: 0xd62246, hat: 'king', perk: 'coin', price: -1, how: 'Finish level 30' },
  { id: 'bee', name: 'Bumble Cluck', desc: 'Makes honey. Refuses to explain.', body: 0xffd23b, wing: 0xe8f4ff, tip: 0xb8d8f0, beak: 0xff8a1c, comb: 0xffd23b, hat: 'bee', back: 'stripes', perk: 'magnet', price: 700 },
  { id: 'penguin', name: 'Not A Penguin', desc: 'Penguins cannot fly. Proof.', body: 0x2f3550, wing: 0x262b44, tip: 0x1a1e32, beak: 0xffa41c, comb: 0x2f3550, hat: 'none', back: 'belly', perk: 'lungs', price: 800 },
  { id: 'cowboy', name: 'Sheriff Drumstick', desc: 'This coop is big enough.', body: 0xe0b078, wing: 0xc08a50, tip: 0x8a5a2b, beak: 0xffa41c, comb: 0xd92c38, hat: 'cowboy', perk: 'coin', price: 1000 },
  { id: 'panda', name: 'Pandacluck', desc: 'Eats, naps, soars.', body: 0xfafafa, wing: 0x2b2338, tip: 0x1d1526, beak: 0xffa41c, comb: 0xe8303f, hat: 'panda', perk: 'heart', price: 1300 },
  { id: 'jack', name: "Jack O'Cluck", desc: 'Lit from within.', body: 0xf0812a, wing: 0xd86a1a, tip: 0x4a8a34, beak: 0xffe14a, comb: 0x4a8a34, hat: 'jack', perk: 'trio', price: 1400 },
  { id: 'sleuth', name: 'Sherlock Combs', desc: 'The case was cracked.', body: 0xc8a888, wing: 0xa87848, tip: 0x6e4229, beak: 0xffb52e, comb: 0xc92a33, hat: 'sleuth', perk: 'xp', price: 1600 },
  { id: 'viking', name: 'Eggbert the Red', desc: 'Raids fridges.', body: 0xe8743a, wing: 0xc85a28, tip: 0x8a3a1c, beak: 0xffc44a, comb: 0xffc44a, hat: 'viking', back: 'spikes', perk: 'shield', price: 1800 },
  { id: 'mummy', name: 'Tutankhawing', desc: 'Well wrapped. Do not reheat.', body: 0xe8dcb8, wing: 0xd8cba6, tip: 0xb8a878, beak: 0xffa41c, comb: 0x2fa8a0, hat: 'mummy', back: 'wraps', perk: 'heart', price: 2000 },
  { id: 'zombie', name: 'Zombie Nugget', desc: 'Back by popular demand.', body: 0x8fbf6a, wing: 0x74a254, tip: 0x4a7038, beak: 0xd8b04a, comb: 0x8a3a5a, hat: 'zombie', perk: 'shield', price: 2200 },
  { id: 'dino', name: 'Tyrannochicken', desc: 'Technically correct.', body: 0x5fae5a, wing: 0x4a9a4a, tip: 0xff8a2b, beak: 0xffd23b, comb: 0xff8a2b, hat: 'dino', back: 'spikes', perk: 'speed', price: 2500 },
  { id: 'disco', name: 'Disco Hen', desc: 'Stayin\' a flight risk.', body: 0xff8be0, wing: 0xffd23b, tip: 0x6fe8ff, beak: 0xffa41c, comb: 0xff3da6, hat: 'disco', back: 'star', perk: 'trio', price: 2700 },
  { id: 'vampire', name: 'Count Cluckula', desc: 'Allergic to garlic butter.', body: 0xe6e0f0, wing: 0x4a2a4a, tip: 0x2b1b2e, beak: 0xd8a03a, comb: 0xb01f38, hat: 'vampire', back: 'darkcape', perk: 'turn', price: 3000 },
  { id: 'hero', name: 'Captain Poultry', desc: 'Is it a bird? Yes.', body: 0x4f9df5, wing: 0x3f86e0, tip: 0xffd23b, beak: 0xffb52e, comb: 0xe8303f, hat: 'hero', back: 'cape', perk: 'rush', price: 3400 },
  { id: 'samurai', name: 'Shogun Yolk', desc: 'Honour. Discipline. Corn.', body: 0xf4ecd8, wing: 0x6e1a30, tip: 0xffc629, beak: 0xffa41c, comb: 0x8f2440, hat: 'samurai', back: 'armor', perk: 'shield', price: 3800 },
  { id: 'jet', name: 'Rocket Hen', desc: 'Wings are a backup system.', body: 0xf0f4ff, wing: 0xe8303f, tip: 0xb8c0cf, beak: 0xffb52e, comb: 0xe8303f, hat: 'goggles', back: 'jet', perk: 'speed', price: 4200 },
  { id: 'frost', name: 'Frostfeather', desc: 'Keep frozen until flight.', body: 0xd6f2ff, wing: 0x9adcff, tip: 0x5ab4e8, beak: 0x7f9ff0, comb: 0x7fc8f0, hat: 'frost', glow: 0.25, perk: 'time', price: 4600 },
  { id: 'unicorn', name: 'Unicluck', desc: 'Real. Ask anyone.', body: 0xfff4fb, wing: 0xffd0ec, tip: 0xb57bff, beak: 0xffc44a, comb: 0xff6fae, hat: 'unicorn', perk: 'xp', price: 5200 },
  { id: 'neon', name: 'Neon Hen', desc: 'Loud. Even when silent.', body: 0x241a4a, wing: 0x2f2264, tip: 0x2de2ff, beak: 0xffe14a, comb: 0xff3da6, hat: 'neon', back: 'neon', perk: 'rush', price: 6000 },
  { id: 'ghost', name: 'Boo Hen', desc: 'Passed over. Kept flying.', body: 0xe8fff4, wing: 0xc8f5e4, tip: 0x9fe8d0, beak: 0xb8e8d8, comb: 0xa8f0d8, hat: 'halo', glow: 0.8, perk: 'shield', price: -1, how: 'Earn 60 stars' },
  { id: 'dragon', name: 'Dragon Roost', desc: 'Breathes mild salsa.', body: 0xd62f3a, wing: 0xb01f38, tip: 0xffb52e, beak: 0xffd23b, comb: 0xffb52e, hat: 'dragon', back: 'dspikes', perk: 'turn', price: -1, how: 'Earn 120 stars' },
  { id: 'golden', name: 'The Golden Goose', desc: 'Still a chicken. Very shiny.', body: 0xffcf3a, wing: 0xffb81f, tip: 0xfff0a0, beak: 0xff9a1c, comb: 0xffe88a, hat: 'none', glow: 0.7, perk: 'coin', price: -1, how: 'Find 40 golden eggs' },
  { id: 'emperor', name: 'Emperor Pip', desc: 'Two journeys. One small chicken.', body: 0xfff6e0, wing: 0xb57bff, tip: 0x7a2fd0, beak: 0xffa41c, comb: 0xffc629, hat: 'emperor', back: 'royal', perk: 'heart', price: -1, how: 'Finish level 60' },
  { id: 'globe', name: 'Globetrotter', desc: 'Has a stamp for that.', body: 0xf2d9a8, wing: 0x3f9d8f, tip: 0x1f5f6a, beak: 0xffa41c, comb: 0xd92c38, hat: 'goggles', back: 'none', perk: 'magnet', price: -1, how: 'Visit all 20 lands' },
  { id: 'coach', name: 'Professor Peck', desc: 'Marks your landings. In red.', body: 0x8fa8d8, wing: 0x5a74b8, tip: 0x2f3f7a, beak: 0xffb52e, comb: 0xe8303f, hat: 'grad', perk: 'turn', price: -1, how: 'All 12 school golds' },
  { id: 'poet', name: 'William Shakesbeak', desc: 'To brood, or not to brood.', body: 0xe8d8f0, wing: 0x8a5ab0, tip: 0x4a2a6a, beak: 0xffa41c, comb: 0xc92a33, hat: 'top', perk: 'xp', price: -1, how: 'Spell 7 daily words' },
  { id: 'queen', name: 'Queen Cluckopatra', desc: 'Every perch is a throne.', body: 0xfff2d8, wing: 0x2fb0b8, tip: 0x1a5a9a, beak: 0xffb52e, comb: 0x2f6fd0, hat: 'king', perk: 'coin', price: -1, how: 'Win 20 crown runs' },
];
/** Hats that can go on any chicken. A chicken's own hat joins the rack when you own the chicken. */
export const HATLIST = [['party', 'Party hat', 200], ['shades', 'Cool shades', 250], ['bunny', 'Bunny ears', 300], ['propeller', 'Propeller cap', 350], ['grad', 'Scholar cap', 400], ['frog', 'Frog hat', 450], ['santa', 'Winter hat', 500], ['phones', 'Headphones', 600], ['top', 'Top hat', 700], ['sombrero', 'Sombrero', 800], ['cake', 'Birthday cake', 900], ['halo', 'Halo', 1200]].map(([id, name, price]) => ({ id, name, price }));
/** Wing trails: ribbon colours cycle along c; p is the particle colours shed in flight. */
export const TRAILS = [
  { id: 'white', name: 'Vapour', price: 0, c: [0xffffff], p: null }, { id: 'feather', name: 'Loose feathers', price: 250, c: [0xfff6e0], p: [0xffffff, 0xf0e4c8], g: 2, s: 0.7 }, { id: 'petal', name: 'Petals', price: 400, c: [0xffb0d0], p: [0xff8fc0, 0xffd3e4], g: 2, s: 0.6 },
  { id: 'bubble', name: 'Bubbles', price: 550, c: [0xa8f0ff], p: [0xc8f8ff, 0x7fe0ff], g: -4, s: 0.7 }, { id: 'snow', name: 'Snowfall', price: 700, c: [0xd6f2ff], p: [0xffffff, 0xbfeaff], g: 4, s: 0.5 }, { id: 'heart', name: 'Hearts', price: 900, c: [0xff6f91], p: [0xff4563, 0xffa0b8], g: -2, s: 0.8 },
  { id: 'fire', name: 'Hot tail', price: 1200, c: [0xff6a1f, 0xffc83d], p: [0xff5a1f, 0xffc83d, 0xff3d13], g: -3, s: 0.9 }, { id: 'toxic', name: 'Slime', price: 1500, c: [0x9ff56a], p: [0x7be36a, 0xc8ff9a], g: 8, s: 0.7 }, { id: 'neon', name: 'Light cycle', price: 2000, c: [0x2de2ff, 0xff3da6], p: null, w: 1 },
  { id: 'gold', name: 'Gold dust', price: 2600, c: [0xffd23b], p: [0xffd23b, 0xfff0a0, 0xffffff], g: 3, s: 0.6 }, { id: 'rainbow', name: 'Rainbow', price: 3500, c: [0xff4a5e, 0xffa24a, 0xffe14a, 0x7be36a, 0x4fd8ff, 0xb57bff], p: null, w: 1 }, { id: 'galaxy', name: 'Galaxy', price: 4500, c: [0xb57bff, 0x6fe8ff, 0xff8be0], p: [0xffffff, 0xb57bff, 0x6fe8ff], g: 0, s: 0.6, w: 1 },
];
export const PERKS = { speed: 'Flies faster', magnet: 'Longer treat pull', coin: '+15% coins', xp: '+20% rank points', trio: 'Trios score +30%', turn: 'Rolls quicker', rush: 'Longer Cluck Rush', lungs: 'More flaps', time: '+8 seconds', heart: '+1 heart', shield: 'Starts with a shield' };

export function makeChicken(skin, scale = 1, s0 = {}) {
  const s = skin, g = new THREE.Group(), mat = modelMat({ px: 6, mat: s0.ghost ? { transparent: true } : null }), core = new THREE.Group(); g.add(core);
  const plume = new Set([s.body, s.wing, s.tip]), lit = b => (s.glow && plume.has(b[6]) && !b[7] ? [...b.slice(0, 7), s.glow, b[8]] : b);
  const add = (boxes, x, y, z, parent = core) => { const m = new THREE.Mesh(boxGeo(boxes.map(lit)), mat); m.position.set(x, y, z); m.frustumCulled = false; parent.add(m); return m; };
  const grp = (x, y, z, parent = core) => { const q = new THREE.Group(); q.position.set(x, y, z); parent.add(q); return q; };
  const sh = mixHex(s.body, 0x6a4a5a, 0.16);
  const body = add([[0, -0.5, 0, 1.0, 0.92, 1.35, s.body], [0, -0.42, 0.55, 0.86, 0.8, 0.45, s.body], [0, -0.6, -0.05, 0.8, 0.16, 1.0, sh], [0, -0.2, -0.68, 0.78, 0.6, 0.3, s.body], ...(BACK[s.back] || [])], 0, 0, 0);
  // a tail of three feathers that can fan out
  const tail = grp(0, 0.12, -0.7); add([[0, 0, -0.1, 0.6, 0.5, 0.4, s.wing], [0, 0.22, -0.34, 0.3, 0.52, 0.34, s.tip]], 0, 0, 0, tail);
  const fans = [1, -1].map(k => { const q = grp(0.14 * k, 0.02, -0.12, tail); add([[0.06 * k, 0.06, -0.26, 0.17, 0.46, 0.4, s.wing], [0.07 * k, 0.3, -0.42, 0.15, 0.26, 0.24, s.tip]], 0, 0, 0, q); return { q, k }; });
  const neck = grp(0, 0.34, 0.62), head = grp(0, 0, 0, neck);
  const eye = mirror([[0.33, 0.28, 0.12, 0.06, 0.26, 0.24, 0xffffff], [0.355, 0.3, 0.17, 0.05, 0.17, 0.14, 0x1d1526], [0.375, 0.38, 0.19, 0.03, 0.07, 0.06, 0xffffff, 1], [0.335, 0.12, 0.16, 0.04, 0.1, 0.14, 0xff9d9d]]);
  add([[0, -0.16, -0.05, 0.6, 0.4, 0.56, s.body], [0, 0.06, 0, 0.66, 0.6, 0.64, s.body], ...eye, [0, 0.16, 0.42, 0.26, 0.14, 0.3, s.beak], ...HATS[s.hat]], 0, 0, 0, head);
  const comb = grp(0, 0.6, -0.04, head); if (['none', 'halo', 'shades', 'bunny', 'phones'].includes(s.hat)) add([[0, 0.02, 0.2, 0.14, 0.2, 0.18, s.comb], [0, 0.02, 0, 0.14, 0.32, 0.2, s.comb], [0, -0.02, -0.2, 0.14, 0.22, 0.18, s.comb]], 0, 0, 0, comb);
  const jaw = grp(0, 0.15, 0.3, head); add([[0, -0.08, 0.08, 0.2, 0.1, 0.22, mixHex(s.beak, 0x803000, 0.25)]], 0, 0, 0, jaw);
  const wattle = grp(0, 0.06, 0.34, head); add([[0.07, -0.18, 0, 0.1, 0.2, 0.1, s.comb], [-0.07, -0.18, 0, 0.1, 0.2, 0.1, s.comb]], 0, 0, 0, wattle);
  const lids = add(mirror([[0.36, 0.27, 0.125, 0.07, 0.28, 0.26, mixHex(s.body, 0x6a4a5a, 0.28)]]), 0, 0, 0, head); lids.visible = false;
  // wings in three parts, so the beat travels from shoulder to feather tip
  const wings = [1, -1].map(k => {
    const root = grp(0.48 * k, 0.2, 0.12); add([[0.42 * k, -0.06, 0, 0.9, 0.14, 0.86, s.wing], [0.42 * k, -0.05, -0.5, 0.84, 0.1, 0.24, s.tip]], 0, 0, 0, root);
    const tip = grp(0.86 * k, 0, 0, root); add([[0.27 * k, -0.05, 0.02, 0.6, 0.11, 0.74, s.wing], [0.27 * k, -0.04, -0.42, 0.54, 0.08, 0.26, s.tip]], 0, 0, 0, tip);
    const fin = grp(0.54 * k, 0, 0, tip); add([[0.16 * k, -0.04, 0.12, 0.34, 0.08, 0.24, s.tip], [0.13 * k, -0.04, -0.14, 0.28, 0.07, 0.22, s.tip], [0.08 * k, -0.04, -0.4, 0.2, 0.07, 0.24, s.tip]], 0, 0, 0, fin);
    return { root, tip, fin, k };
  });
  const legs = [1, -1].map(k => { const hip = grp(0.24 * k, -0.42, -0.2); add([[0, -0.46, 0, 0.1, 0.46, 0.1, s.beak], [0, -0.5, 0.1, 0.3, 0.08, 0.36, s.beak]], 0, 0, 0, hip); return { hip, k }; });
  g.scale.setScalar(scale);
  g.userData = { core, body, tail, fans, neck, head, comb, jaw, wattle, lids, wings, legs, mat, t: null, sp: {}, blink: 2, gait: 0 };
  return g;
}
/** Damped spring kept per chicken: gives every joint weight, overshoot and follow-through. */
const spring = (d, k, to, w, z, dt) => { const s = (d.sp[k] ||= { x: to, v: 0 }); for (let n = Math.ceil(dt / 0.01), h = dt / n; n > 0; n--) { s.v += (w * w * (to - s.x) - 2 * z * w * s.v) * h; s.x += s.v * h; } return s; };
/** Pose the chicken from flight state. t is seconds, s: {flap, tuck, phi, alpha, sx, sy, land, run, hurt, dance, effort, look, cluck} */
export function poseChicken(g, t, s) {
  const d = g.userData, dt = d.t == null ? 0 : Math.min(0.06, Math.max(0, t - d.t)), k = s.tuck, dance = s.dance || 0; d.t = t;
  // --- wings. A stroke: quick lift, hard beat down, soft recovery. Between strokes, a glide that breathes.
  let a; if (s.flap > 0) { const u = 1 - s.flap; a = u < 0.2 ? 0.2 + 5.2 * u : 1.24 * Math.cos((u - 0.2) / 0.8 * Math.PI * 1.12) - 0.12; } else { const e = s.effort || 0; a = 0.17 + Math.sin(t * (6 + e * 4)) * (0.07 + 0.2 * e); }
  if (dance > 0) a = 0.7 + Math.sin(t * 15) * 0.55; if (s.hurt > 0) a = 0.6 + Math.sin(t * 34) * 0.5;
  const R = spring(d, 'wing', a, s.flap > 0 ? 42 : 17, s.flap > 0 ? 0.75 : 0.6, dt), T = spring(d, 'tip', clampA(-R.v * 0.055 + 0.08), 26, 0.55, dt), F = spring(d, 'fin', clampA(-R.v * 0.05 - T.v * 0.02 + 0.05), 20, 0.5, dt), K = spring(d, 'tuck', k, 16, 0.72, dt).x, X = spring(d, 'sx', s.sx, 13, 0.55, dt), Y = spring(d, 'sy', s.sy || 0, 12, 0.6, dt);
  for (const w of d.wings) {
    const as = X.x * w.k * 0.2, o = 1 - K;
    w.root.rotation.set(Y.x * -0.2 - R.v * 0.012 * o, w.k * K * 1.15, w.k * ((R.x + as) * o - 0.35 * K)); w.tip.rotation.set(-R.v * 0.01 * o, w.k * K * 0.55, w.k * (T.x + as) * o); w.fin.rotation.set(0, w.k * K * 0.3, w.k * (F.x + as * 0.8) * o);
  }
  // --- body: bobs against the wings, squashes on impact, stretches in a dive
  const sq = spring(d, 'sq', (s.squash || 0) + K * -0.12, 24, 0.32, dt).x, hop = dance > 0 ? Math.abs(Math.sin(t * 7)) : 0; d.core.position.y = clampA(-R.v * 0.011) * (1 - K) + hop * 0.55; d.core.scale.set(1 + sq * 0.5, 1 - sq + (hop - 0.5) * (dance > 0 ? 0.12 : 0), 1 + sq * 0.35);
  d.core.rotation.set(clampA(R.v * 0.006) * (1 - K), dance > 0 ? Math.sin(t * 3.5) * 0.7 : 0, (dance > 0 ? Math.sin(t * 7) * 0.16 : 0) + (s.hurt > 0 ? Math.sin(t * 40) * 0.22 * s.hurt : 0));
  // --- head: real chickens hold it level, so it cancels bank and bob, then looks where it is going
  const lx = s.look ? s.look[0] : 0, ly = s.look ? s.look[1] : 0, hy = spring(d, 'hy', -s.sx * 0.42 + lx * 0.5, 11, 0.7, dt), hx = spring(d, 'hx', -s.alpha * 1.2 - (s.sy || 0) * 0.22 - ly * 0.4 + K * 0.18, 12, 0.65, dt);
  d.neck.rotation.set(hx.x, hy.x, s.phi * 0.62); d.neck.position.set(0, 0.34 - d.core.position.y * 0.6, 0.62 + K * 0.1 + (s.run ? Math.sin(d.gait * 2) * 0.09 : 0)); d.comb.rotation.set(spring(d, 'cb', clampA(-hx.v * 0.12 - R.v * 0.02), 22, 0.25, dt).x - K * 0.5, 0, spring(d, 'cz', clampA(-hy.v * 0.14), 20, 0.25, dt).x); d.wattle.rotation.set(spring(d, 'wt', clampA(R.v * 0.05) + K * 0.6, 16, 0.22, dt).x, 0, spring(d, 'wz', clampA(-X.v * 0.12), 14, 0.22, dt).x);
  d.blink -= dt; if (d.blink < -0.11) d.blink = 1.4 + ((t * 7.31) % 1) * 3; d.lids.visible = d.blink < 0 || s.hurt > 0.55; d.jaw.rotation.x = spring(d, 'jaw', s.cluck || s.hurt > 0 || dance > 0 && Math.sin(t * 14) > 0 ? 0.6 : s.flap > 0.5 ? 0.25 : 0, 40, 0.6, dt).x;
  // --- tail steers and fans open for slow flight, landings and hard turns
  d.tail.rotation.set(Y.x * 0.38 - 0.08 - R.v * 0.01, X.x * 0.34 + X.v * 0.02, 0); const fan = spring(d, 'fan', Math.min(1, Math.abs(s.sx) * 0.5 + (s.land || 0) + Math.max(0, s.sy || 0) * 0.35 + (dance > 0 ? 0.8 : 0)) * (1 - K), 14, 0.5, dt).x; for (const q of d.fans) q.q.rotation.set(0, -q.k * (0.06 + fan * 0.55), -q.k * fan * 0.25);
  // --- legs: tucked back in flight, trailing in turns, running when the ground is close
  d.gait += dt * (s.run ? 17 : 5); const L = spring(d, 'leg', s.run ? 0.25 : 1.15 - (s.land || 0) * 1.15 - Math.max(0, R.v) * 0.012, 13, 0.6, dt).x; for (const q of d.legs) q.hip.rotation.set(L + Math.sin(d.gait + (q.k > 0 ? 0 : Math.PI)) * (s.run ? 0.95 : 0.07), 0, -X.x * 0.22);
}
const clampA = v => (v < -0.9 ? -0.9 : v > 0.9 ? 0.9 : v);

// ---------------------------------------------------------------- flying buddies
const bud = (b, w, x = []) => [[0, -0.4, 0, 0.8, 0.74, 0.8, b], [0, 0.18, 0.2, 0.62, 0.55, 0.56, b], [0, 0.32, 0.54, 0.2, 0.13, 0.2, 0xff9420], ...mirror([[0.32, 0.38, 0.3, 0.05, 0.17, 0.15, 0x1d1526], [0.33, 0.46, 0.34, 0.05, 0.06, 0.06, 0xffffff, 1], [0.72, -0.06, -0.02, 0.66, 0.12, 0.6, w], [0.18, -0.58, 0.1, 0.16, 0.2, 0.24, 0xff9420]]), [0, 0, -0.5, 0.36, 0.3, 0.26, w], ...x];
/** need: golden eggs to hatch. Power grows from level 1 to 5 as the buddy flies with you. */
export const BUDDIES = [
  { id: 'peep', name: 'Peep', need: 0, desc: 'Darts off to fetch treats', boxes: bud(0xffe14a, 0xffc929, [[0, 0.7, 0.16, 0.1, 0.22, 0.1, 0xffc929]]) },
  { id: 'puff', name: 'Puff', need: 3, desc: 'Refills your wings when you tire', boxes: bud(0xf4f8ff, 0xc8dcff, [[0, 0.68, 0.15, 0.66, 0.24, 0.6, 0xffffff, 0.2], [0.2, 0.86, 0.1, 0.34, 0.2, 0.34, 0xffffff, 0.2]]) },
  { id: 'sparky', name: 'Sparky', need: 7, desc: 'Charges the Cluck Rush', boxes: bud(0xffa02b, 0xff6a1f, [[0, 0.7, 0.16, 0.12, 0.34, 0.12, 0xffe14a, 1], [0.16, 0.66, 0.1, 0.1, 0.22, 0.1, 0xffe14a, 1], [-0.16, 0.66, 0.1, 0.1, 0.22, 0.1, 0xffe14a, 1]]) },
  { id: 'dot', name: 'Dot', need: 12, desc: 'Mends a lost heart', boxes: bud(0xff5a6e, 0xd6293e, [[0.2, 0.33, -0.05, 0.2, 0.05, 0.2, 0x2b2338], [-0.2, 0.33, -0.2, 0.2, 0.05, 0.2, 0x2b2338], ...mirror([[0.14, 0.7, 0.24, 0.05, 0.28, 0.05, 0x2b2338]])]) },
  { id: 'tock', name: 'Tock', need: 18, desc: 'Every trio adds time', boxes: bud(0xe0a63c, 0x9a6632, [[0, -0.22, 0.4, 0.5, 0.5, 0.06, 0xfff6e0, 0.7], [0, 0, 0.44, 0.06, 0.24, 0.05, 0x2b2338], [0, 0.7, 0.16, 0.34, 0.12, 0.34, 0x8a4a38]]) },
  { id: 'flint', name: 'Flint', need: 25, desc: 'Burns a hazard out of the way', boxes: bud(0x5fae5a, 0xd6462f, [...mirror([[0.18, 0.7, 0.02, 0.1, 0.24, 0.1, 0xffe08a]]), [0, 0.34, -0.3, 0.12, 0.22, 0.2, 0xff8a2b], [0, 0.0, -0.72, 0.16, 0.16, 0.34, 0x5fae5a]]) },
  { id: 'echo', name: 'Echo', need: 33, desc: 'Copies some of every score', boxes: bud(0xb57bff, 0x2de2ff, [[0, 0.7, 0.16, 0.12, 0.26, 0.3, 0xff3da6, 0.8], [0, 0.4, 0.3, 0.7, 0.14, 0.12, 0x2b2338]]) },
  { id: 'shelly', name: 'Shelly', need: 42, desc: 'Takes a hit for you', boxes: bud(0x7bd68a, 0x4fa86a, [[0, 0.18, -0.16, 0.92, 0.34, 0.9, 0x8a5a2b], [0, 0.46, -0.16, 0.6, 0.18, 0.6, 0xa8743c]]) },
];
export const BUDXP = [0, 3, 8, 16, 30]; // flights needed for each level

export const chickBoxes = [[0, -0.4, 0, 0.8, 0.7, 0.8, 0xffe14a], [0, 0.15, 0.2, 0.6, 0.55, 0.56, 0xffe96e], [0, 0.32, 0.54, 0.18, 0.12, 0.18, 0xff9420], ...mirror([[0.31, 0.38, 0.3, 0.05, 0.16, 0.14, 0x1d1526], [0.45, -0.15, 0, 0.14, 0.36, 0.5, 0xffc929], [0.18, -0.58, 0.1, 0.16, 0.2, 0.24, 0xff9420]])];
export const crowBoxes = [[0, -0.5, 0, 1.0, 0.9, 1.6, 0x2c2740], [0, 0.1, 0.9, 0.7, 0.66, 0.7, 0x352f4d], [0, 0.22, 1.42, 0.24, 0.2, 0.5, 0xf2b632], ...mirror([[0.36, 0.42, 1.02, 0.05, 0.2, 0.2, 0xff3d4f, 1], [1.1, 0, 0, 1.4, 0.14, 0.9, 0x221d33], [2.1, 0.02, -0.1, 0.8, 0.1, 0.6, 0x4a3f73]]), [0, -0.1, -1.1, 0.7, 0.12, 0.8, 0x221d33], [0, 0.74, 0.8, 0.8, 0.12, 0.8, 0x6b2f9e], [0, 0.84, 0.75, 0.5, 0.34, 0.5, 0x7f3dbb]];

// ---------------------------------------------------------------- collectibles (greys take the tint)
const W = 0xffffff, L = 0xdedede, D = 0xb4b4b4;
export const ITEMS = {
  corn: [[0, -0.8, 0, 0.6, 1.5, 0.6, W, 0.35], [0, 0.6, 0, 0.36, 0.3, 0.36, L, 0.35], [0.32, -1, 0, 0.16, 1.0, 0.5, 0x58b53c], [-0.32, -1, 0, 0.16, 1.0, 0.5, 0x4aa033]],
  shell: [[0, -0.7, 0, 0.5, 0.4, 0.4, D, 0.3], [0, -0.35, 0, 1.3, 0.6, 0.5, W, 0.3], [0, 0.2, 0, 1.0, 0.4, 0.42, L, 0.3], [0, 0.5, 0, 0.5, 0.25, 0.3, W, 0.3], [0, 0.0, 0.28, 0.3, 0.3, 0.14, 0xfff6e0, 0.8]],
  candy: [[0, -0.5, 0, 1.0, 1.0, 1.0, W, 0.35], [0.7, -0.35, 0, 0.4, 0.7, 0.5, L, 0.3], [-0.7, -0.35, 0, 0.4, 0.7, 0.5, L, 0.3], [0.15, -0.52, 0, 0.2, 1.04, 1.04, 0xfff4e8, 0.4]],
  blossom: [[0.45, -0.2, 0, 0.55, 0.5, 0.24, W, 0.4], [-0.45, -0.2, 0, 0.55, 0.5, 0.24, W, 0.4], [0, 0.25, 0, 0.5, 0.55, 0.24, L, 0.4], [0.26, -0.72, 0, 0.48, 0.5, 0.24, L, 0.4], [-0.26, -0.72, 0, 0.48, 0.5, 0.24, L, 0.4], [0, -0.22, 0, 0.36, 0.36, 0.4, 0xffe05a, 0.9]],
  scarab: [[0, -0.3, 0, 0.9, 0.5, 1.2, W, 0.35], [0, -0.26, 0.7, 0.6, 0.4, 0.3, D, 0.3], [0, 0.18, 0, 0.12, 0.08, 1.1, 0xffd34a, 0.8], [0.62, -0.1, 0, 0.5, 0.1, 0.8, 0xffd34a, 0.6], [-0.62, -0.1, 0, 0.5, 0.1, 0.8, 0xffd34a, 0.6]],
  flake: [[0, -0.85, 0, 0.24, 1.7, 0.24, W, 0.6], [0, -0.12, 0, 1.7, 0.24, 0.24, W, 0.6], [0, -0.12, 0, 1.2, 0.2, 0.22, L, 0.6, [0, 0, 0.785]], [0, -0.12, 0, 1.2, 0.2, 0.22, L, 0.6, [0, 0, -0.785]], [0, -0.2, 0, 0.44, 0.44, 0.4, 0xffffff, 1]],
  shroom: [[0, -0.8, 0, 0.44, 0.8, 0.44, 0xfff0d8, 0.4], [0, -0.1, 0, 1.3, 0.5, 1.3, W, 0.5], [0, 0.35, 0, 0.8, 0.3, 0.8, L, 0.5], [0.4, 0.36, 0.3, 0.26, 0.1, 0.26, 0xfff7e6, 1], [-0.35, 0.36, -0.3, 0.26, 0.1, 0.26, 0xfff7e6, 1]],
  ember: [[0, -0.8, 0, 0.5, 0.4, 0.5, D, 0.8], [0, -0.5, 0, 1.0, 0.7, 1.0, W, 0.8], [0, 0.15, 0, 0.6, 0.5, 0.6, L, 0.9], [0, 0.6, 0, 0.26, 0.3, 0.26, 0xfff3b0, 1]],
  battery: [[0, -0.8, 0, 0.8, 1.4, 0.8, 0x22253f], [0, -0.55, 0, 0.86, 0.35, 0.86, W, 1], [0, 0.0, 0, 0.86, 0.35, 0.86, W, 1], [0, 0.6, 0, 0.36, 0.24, 0.36, 0xd5dcee]],
  star: [[0, -0.35, 0, 0.8, 0.8, 0.4, W, 0.8], [0, 0.35, 0, 0.36, 0.55, 0.36, L, 0.8], [0.62, -0.05, 0, 0.5, 0.34, 0.36, L, 0.8], [-0.62, -0.05, 0, 0.5, 0.34, 0.36, L, 0.8], [0.36, -0.8, 0, 0.32, 0.55, 0.36, L, 0.8], [-0.36, -0.8, 0, 0.32, 0.55, 0.36, L, 0.8]],
  ...ITEMS2,
};
export const POWER = {
  magnet: [[0, -0.1, 0, 1.4, 0.5, 0.5, 0xe8303f, 0.4], [0.5, -0.9, 0, 0.4, 0.9, 0.5, 0xe8303f, 0.4], [-0.5, -0.9, 0, 0.4, 0.9, 0.5, 0xe8303f, 0.4], [0.5, -1.1, 0, 0.42, 0.3, 0.52, 0xf4f7ff, 0.6], [-0.5, -1.1, 0, 0.42, 0.3, 0.52, 0xf4f7ff, 0.6]],
  shield: [[0, -0.2, 0, 1.4, 1.0, 0.3, 0x3fb7ff, 0.5], [0, -0.7, 0, 1.0, 0.5, 0.3, 0x3fb7ff, 0.5], [0, -1.05, 0, 0.5, 0.4, 0.3, 0x3fb7ff, 0.5], [0, -0.5, 0.1, 0.3, 1.0, 0.3, 0xffffff, 0.8], [0, -0.05, 0.1, 0.9, 0.3, 0.3, 0xffffff, 0.8]],
  clock: [[0, -0.8, 0, 1.6, 1.6, 0.4, 0xffc629, 0.4], [0, -0.6, 0.1, 1.2, 1.2, 0.34, 0xfffbe8, 0.6], [0, 0, 0.2, 0.16, 0.5, 0.3, 0x2b1b2e], [0.2, -0.08, 0.2, 0.44, 0.16, 0.3, 0x2b1b2e], [0, 0.8, 0, 0.4, 0.2, 0.3, 0xffc629]],
  chili: [[0, -0.3, 0, 0.5, 0.7, 0.5, 0xff3d1f, 0.8], [0.12, -0.8, 0, 0.4, 0.6, 0.4, 0xff5a1f, 0.8], [0.35, -1.1, 0, 0.3, 0.4, 0.3, 0xffa01f, 0.9], [0, 0.4, 0, 0.36, 0.2, 0.36, 0x4fae3a], [0, 0.55, 0, 0.12, 0.4, 0.12, 0x4fae3a]],
  heart: [[0.34, -0.1, 0, 0.6, 0.6, 0.4, 0xff4563, 0.6], [-0.34, -0.1, 0, 0.6, 0.6, 0.4, 0xff4563, 0.6], [0, -0.45, 0, 1.1, 0.5, 0.4, 0xff4563, 0.6], [0, -0.8, 0, 0.5, 0.4, 0.4, 0xff4563, 0.6]],
  ...POWER2,
};
export const goldenEgg = [[0, -0.9, 0, 1.0, 0.4, 1.0, 0xf2a81d, 0.7], [0, -0.55, 0, 1.4, 1.0, 1.4, 0xffc629, 0.7], [0, 0.4, 0, 1.0, 0.45, 1.0, 0xffdc5e, 0.8], [0, 0.8, 0, 0.5, 0.25, 0.5, 0xfff0a0, 0.9], [0.3, 0.1, 0.72, 0.3, 0.3, 0.06, 0xffffff, 1]];
export const whiteEgg = [[0, -0.4, 0, 0.5, 0.2, 0.5, 0xe9dfc8], [0, -0.22, 0, 0.7, 0.5, 0.7, 0xfffaf0, 0.3], [0, 0.26, 0, 0.45, 0.2, 0.45, 0xffffff, 0.3]];
export const foxTarget = [[0, 0, 0, 9, 0.5, 9, 0xf7f3e6, 0.3], [0, 0.3, 0, 6.4, 0.5, 6.4, 0xe8303f, 0.4], [0, 0.6, 0, 3.6, 0.5, 3.6, 0xf7f3e6, 0.3], [0, 1, 0, 1.9, 2.4, 1.5, 0xf07a28], [0, 3, 0.4, 1.9, 1.5, 1.6, 0xf58a35], [0, 3.1, 1.4, 0.7, 0.6, 0.7, 0xfff3e0], [0, 3.4, 1.8, 0.3, 0.3, 0.2, 0x1d1526], [0.6, 4.4, 0.4, 0.5, 0.9, 0.4, 0xf07a28], [-0.6, 4.4, 0.4, 0.5, 0.9, 0.4, 0xf07a28], [0.5, 3.8, 1.21, 0.3, 0.3, 0.06, 0x1d1526], [-0.5, 3.8, 1.21, 0.3, 0.3, 0.06, 0x1d1526], [0, 1.4, -1.4, 0.8, 0.8, 1.9, 0xf07a28, 0, [0.6, 0, 0]], [0, 2.6, -2.3, 0.7, 0.7, 0.7, 0xfff3e0]];

/** Nest on a tower: origin is the nest centre. */
export function nestBoxes() {
  const b = [[0, -3.2, 0, 9, 1.4, 9, 0x8a5a2b], [0, -2.2, 0, 7, 0.8, 7, 0xd9a441]];
  for (let i = 0; i < 12; i++) { const a = i / 12 * TAU; b.push([Math.cos(a) * 4.6, -2.6 + (i % 3) * 0.3, Math.sin(a) * 4.6, 3, 1.5, 1.6, i % 2 ? 0xb87a34 : 0xe0ad55, 0, [0.1, -a + Math.PI / 2, 0]]); }
  b.push([0, -64, 0, 3, 61, 3, 0x7a4d28], [2.4, -14, 0, 0.8, 12, 0.8, 0x6a4020, 0, [0, 0, -0.4]], [-2.4, -14, 0, 0.8, 12, 0.8, 0x6a4020, 0, [0, 0, 0.4]]);
  return b;
}
/** Elliptical pixel gate facing +Z. */
export function gateBoxes(rx, ry) {
  const b = [], n = 20;
  for (let i = 0; i < n; i++) { const a = (i + 0.5) / n * TAU, l = Math.hypot(Math.sin(a) * rx, Math.cos(a) * ry) * TAU / n + 0.5; b.push([Math.cos(a) * rx, Math.sin(a) * ry - 0.45, 0, l, 0.9, 0.9, i % 2 ? 0xffffff : 0xc8c8c8, 0.75, [0, 0, Math.atan2(Math.cos(a) * ry, -Math.sin(a) * rx)]]); }
  return b;
}

// ---------------------------------------------------------------- scenery
const tree = (t, l1, l2, h = 8) => [[0, -2, 0, 1.6, h, 1.6, t], [0, h - 3.5, 0, 8, 4.5, 8, l1], [0, h + 0.5, 0, 6, 3, 6, l2], [2.6, h - 4.2, 2.2, 4, 3.4, 4, l2], [0, h + 3, 0, 3.2, 1.8, 3.2, l1]];
const pine = (l1, l2) => [[0, -2, 0, 1.4, 5, 1.4, 0x5b3d2a], [0, 2.4, 0, 7.4, 2.6, 7.4, l1], [0, 4.9, 0, 5.8, 2.6, 5.8, l2], [0, 7.4, 0, 4.2, 2.6, 4.2, l1], [0, 9.8, 0, 2.6, 2.4, 2.6, l2], [0, 12, 0, 1.1, 2, 1.1, 0xffffff]];
const tower = (w, h, d, c, trim) => [[0, -8, 0, w, h + 8, d, c, 0.5], [0, h, 0, w * 0.7, 5, d * 0.7, c, 0.5], [0, h + 5, 0, 1, 12, 1, 0x8b93a7], [0, h + 17, 0, 1.6, 1.6, 1.6, 0xff3355, 1], [w / 2 + 0.3, h * 0.35, 0, 0.8, h * 0.5, d * 0.3, trim, 1], [0, h - 1, 0, w + 0.8, 1.2, d + 0.8, trim, 1], [0, h * 0.2, d / 2 + 0.3, w * 0.5, 5, 0.6, trim, 0.9]];
const mush = (s, cap, dot, h) => [[0, -2, 0, 2.6 * s, h + 2, 2.6 * s, 0xf0dcc0], [0, h - 1.4, 0, 9 * s, 1.4, 9 * s, 0xd8b8a8, 0.2], [0, h, 0, 11 * s, 2.4 * s, 11 * s, cap, 0.3], [0, h + 2.4 * s, 0, 7.5 * s, 1.8 * s, 7.5 * s, cap, 0.3], [2.5 * s, h + 2.4 * s, 4 * s, 2 * s, 0.5, 2 * s, dot, 1], [-4 * s, h + 2.4 * s, -1 * s, 2 * s, 0.5, 2 * s, dot, 1], [1 * s, h + 4.2 * s, -1 * s, 2 * s, 0.5, 2 * s, dot, 1], [5.4 * s, h + 0.5, 1 * s, 0.5, 1.4 * s, 2 * s, dot, 1]];
const donut = (c1, c2) => { const b = []; for (let i = 0; i < 16; i++) { const a = (i + 0.5) / 16 * TAU, r = 16; b.push([Math.cos(a) * r, Math.sin(a) * r - 3, 0, 6.8, 6, 6, 0xe8b066, 0, [0, 0, a + Math.PI / 2]], [Math.cos(a) * r, Math.sin(a) * r - 2.4, 1.2, 6.9, 4.6, 5, i % 4 ? c1 : c2, 0.2, [0, 0, a + Math.PI / 2]]); } return b; };
export const PROPS = {
  oak: tree(0x7a5230, 0x4f9e3a, 0x65b845), maple: tree(0x6b4528, 0xd9822b, 0xeba53d), sakura: tree(0x5a3b34, 0xff9ec4, 0xffbdd8, 9), sakuraW: tree(0x5a3b34, 0xffd3e4, 0xfff0f6, 8),
  barn: [[0, -3, 0, 14, 12, 18, 0xc23b32], [0, 9, 0, 15, 2.6, 19, 0x7a3a30], [0, 11.6, 0, 10, 2.4, 19, 0x7a3a30], [0, 14, 0, 5, 1.6, 19, 0x7a3a30], [0, 0, 9.1, 5, 6, 0.4, 0xf4eee0], [0, 0.6, 9.3, 4, 4.8, 0.4, 0x8f2a26], [0, 9.5, 9.6, 2.6, 2.2, 0.4, 0xf4eee0]],
  silo: [[0, -3, 0, 6, 22, 6, 0xc9ccd4], [0, 19, 0, 5, 2, 5, 0x9aa2b2], [0, 21, 0, 3, 1.4, 3, 0x9aa2b2], [0, 6, 0, 6.3, 0.8, 6.3, 0x9aa2b2], [0, 12, 0, 6.3, 0.8, 6.3, 0x9aa2b2]],
  mill: [[0, -3, 0, 7, 12, 7, 0xf1e6cf], [0, 9, 0, 6, 8, 6, 0xe6d8bb], [0, 17, 0, 7, 3, 7, 0xa8483a], [0, 14.5, 4, 1, 1, 2, 0x5b3d2a], [0, 7, 5, 1.4, 17, 0.4, 0xfaf6ea, 0, [0, 0, 0.5]], [0, 14.8, 5, 17, 1.4, 0.4, 0xfaf6ea, 0, [0, 0, 0.5]]],
  hay: [[0, -1, 0, 3.4, 3.6, 3.4, 0xe3b748], [0, 0.6, 0, 3.6, 0.4, 3.6, 0xb88a2c]], pumpkin: [[0, -0.5, 0, 2.6, 2.2, 2.6, 0xf0812a], [0, 1.6, 0, 0.5, 0.8, 0.5, 0x4a8a34]],
  tuft: [[0, -0.6, 0, 0.4, 1.8, 0.4, 0x6cc04a], [0.5, -0.6, 0.3, 0.4, 1.3, 0.4, 0x58a83c], [-0.4, -0.6, -0.3, 0.4, 1.5, 0.4, 0x7ccf58]], flower: [[0, -0.6, 0, 0.3, 1.6, 0.3, 0x58a83c], [0, 0.9, 0, 0.9, 0.6, 0.9, 0xff6f91, 0.3], [0, 1.3, 0, 0.4, 0.3, 0.4, 0xffe14a, 0.6]], flowerY: [[0, -0.6, 0, 0.3, 1.4, 0.3, 0x58a83c], [0, 0.7, 0, 0.9, 0.5, 0.9, 0xffd23b, 0.3]],
  balloon: [[0, 0, 0, 3, 2.4, 3, 0x9a6a3a], [1.2, 2.4, 1.2, 0.2, 4, 0.2, 0x5b3d2a], [-1.2, 2.4, -1.2, 0.2, 4, 0.2, 0x5b3d2a], [0, 6, 0, 6, 3, 6, 0xe8453c], [0, 8.5, 0, 11, 8, 11, 0xffd23b], [0, 10.5, 0, 11.4, 2.4, 11.4, 0xe8453c], [0, 16.5, 0, 7, 2.4, 7, 0xe8453c]],
  palm: [[0, -2, 0, 1.3, 8, 1.3, 0xa87848], [0.4, 6, 0, 1.2, 5, 1.2, 0xb88a58], [3.4, 10.4, 0, 6, 0.6, 1.8, 0x3fae4d, 0, [0, 0, -0.25]], [-2.8, 10.4, 0, 6, 0.6, 1.8, 0x4fc05a, 0, [0, 0, 0.25]], [0.4, 10.4, 3.2, 1.8, 0.6, 6, 0x4fc05a, 0, [0.25, 0, 0]], [0.4, 10.4, -3.2, 1.8, 0.6, 6, 0x3fae4d, 0, [-0.25, 0, 0]], [0.9, 9.6, 0.8, 1, 1, 1, 0x7a4a28]],
  hut: [[0, -3, 0, 8, 8, 8, 0xc79a5b], [0, 5, 0, 11, 1.8, 11, 0xe0bd6c], [0, 6.8, 0, 8, 1.8, 8, 0xd4ad58], [0, 8.6, 0, 4, 1.6, 4, 0xe0bd6c], [0, 0, 4.1, 2.6, 4, 0.3, 0x4a3020]],
  ship: [[0, -2, 0, 9, 6, 26, 0x7a4a28], [0, 3, -9, 9, 5, 8, 0x8f5a32], [0, 2, 15, 5, 4, 6, 0x7a4a28], [0, 3.6, 0, 9.4, 0.8, 27, 0xe0a63c], [0, 4, 3, 1.2, 26, 1.2, 0x5b3d2a], [0, 11, 3.8, 13, 12, 0.6, 0xf7f1de], [0, 15, 4.2, 4, 4, 0.4, 0x2b2338], [0, 28, 3, 0.3, 3, 4, 0x2b2338]],
  rockarch: [[-17, -45, 0, 9, 64, 10, 0xb89468], [17, -45, 0, 9, 64, 10, 0xa88458], [0, 17, 0, 43, 8, 11, 0xc4a276], [0, 24, 0, 30, 3, 9, 0x5fb04a], [-17, 5, 0, 11, 5, 12, 0xc4a276]],
  bush: [[0, -1, 0, 4, 3, 4, 0x3f9a4a], [1.4, -1, 1.2, 2.4, 2.2, 2.4, 0x55b558]],
  lolly: [[0, -2, 0, 0.9, 13, 0.9, 0xfff8f0], [0, 10, 0, 8, 8, 1.8, 0xff5a8a, 0.2], [0, 11.6, 0, 4.8, 4.8, 2.2, 0xfff0f5, 0.2], [0, 12.9, 0, 2.2, 2.2, 2.6, 0xff5a8a, 0.2]], lollyB: [[0, -2, 0, 0.9, 11, 0.9, 0xfff8f0], [0, 8, 0, 7, 7, 1.8, 0x4cc9f0, 0.2], [0, 9.4, 0, 4.2, 4.2, 2.2, 0xfff8d8, 0.2], [0, 10.5, 0, 2, 2, 2.6, 0x4cc9f0, 0.2]],
  cane: [0, 1, 2, 3, 4, 5, 6].map(i => [0, -2 + i * 2.2, 0, 1.6, 2.2, 1.6, i % 2 ? 0xe8303f : 0xfffaf4]).concat([[1.4, 13.4, 0, 3.2, 1.6, 1.6, 0xfffaf4], [3.4, 13.4, 0, 1.6, 1.6, 1.6, 0xe8303f], [4, 11.4, 0, 1.6, 2, 1.6, 0xfffaf4]]),
  gumdrop: [[0, -1, 0, 5, 4, 5, 0x7ddc6a, 0.2], [0, 3, 0, 3.6, 1.6, 3.6, 0x98ea86, 0.2]], gumdropP: [[0, -1, 0, 4, 3.4, 4, 0xb57bff, 0.2], [0, 2.4, 0, 2.8, 1.4, 2.8, 0xcaa0ff, 0.2]],
  donut: donut(0xff7eb6, 0xfff27a), cupcake: [[0, -2, 0, 8, 7, 8, 0xd9a066], [0, 5, 0, 11, 3, 11, 0xffd9ec], [0, 8, 0, 8, 2.6, 8, 0xffc2de], [0, 10.6, 0, 4.6, 2.4, 4.6, 0xffd9ec], [0, 13, 0, 2.4, 2.4, 2.4, 0xe8303f, 0.3]],
  torii: [[-15, -48, 0, 3, 66, 3, 0xe0412f], [15, -48, 0, 3, 66, 3, 0xe0412f], [0, 11, 0, 36, 2.4, 2.4, 0xe0412f], [0, 17, 0, 42, 2.4, 3.4, 0xe0412f], [0, 19.4, 0, 45, 1.6, 4.2, 0x2b2338], [0, 13, 0, 3, 4, 2, 0x2b2338]],
  pagoda: [[0, -3, 0, 10, 9, 10, 0xf3e8d6], [0, 6, 0, 16, 1.6, 16, 0x3b4a6b], [0, 7.6, 0, 8, 5, 8, 0xe0412f], [0, 12.6, 0, 13, 1.6, 13, 0x3b4a6b], [0, 14.2, 0, 6, 5, 6, 0xf3e8d6], [0, 19.2, 0, 10, 1.6, 10, 0x3b4a6b], [0, 20.8, 0, 4, 4, 4, 0xe0412f], [0, 24.8, 0, 7, 1.6, 7, 0x3b4a6b], [0, 26.4, 0, 0.8, 5, 0.8, 0xffc629]],
  bamboo: [[0, -2, 0, 0.8, 15, 0.8, 0x7fbf4a], [1.6, -2, 0.8, 0.8, 12, 0.8, 0x6aad3c], [-1.2, -2, 1.2, 0.8, 13.5, 0.8, 0x8fcc58], [0.4, 10, 0.4, 5, 2, 5, 0x98d862]], lantern: [[0, 0, 0, 3, 3.6, 3, 0xff7a3d, 0.9], [0, 3.6, 0, 2, 0.6, 2, 0x2b2338], [0, -0.6, 0, 2, 0.6, 2, 0x2b2338]],
  cactus: [[0, -2, 0, 2, 11, 2, 0x4a9a52], [2.4, 3, 0, 3, 1.6, 1.6, 0x4a9a52], [3.4, 3, 0, 1.6, 5, 1.6, 0x58ad60], [-2.2, 4.6, 0, 2.6, 1.6, 1.6, 0x4a9a52], [-3, 4.6, 0, 1.6, 4, 1.6, 0x58ad60]],
  pyramid: [0, 1, 2, 3, 4, 5, 6].map(i => [0, -4 + i * 6, 0, 52 - i * 7.4, 6, 52 - i * 7.4, i % 2 ? 0xe6bf72 : 0xd9ae5e]).concat([[0, 38, 0, 5, 5, 5, 0xffd84a, 0.6]]),
  obelisk: [[0, -3, 0, 5, 7, 5, 0xc99a52], [0, 4, 0, 3.4, 20, 3.4, 0xe0b66a], [0, 24, 0, 2, 2.4, 2, 0xffd84a, 0.8], [0, 10, 1.75, 1.4, 8, 0.2, 0x3aa6b8, 0.5]],
  temple: [[-17, -50, 0, 7, 70, 7, 0xe0b66a], [17, -50, 0, 7, 70, 7, 0xe0b66a], [0, 18, 0, 46, 5, 9, 0xd2a254], [0, 23, 0, 38, 3, 8, 0xe6bf72], [0, 19, 4.6, 8, 3, 0.5, 0x3aa6b8, 0.6], [-17, 10, 0, 8, 3, 8, 0x3aa6b8, 0.2], [17, 10, 0, 8, 3, 8, 0x3aa6b8, 0.2]],
  rock: [[0, -2, 0, 6, 5, 5, 0x9a8d80], [2, -2, 1.6, 4, 3.6, 4, 0x887c70]], bone: [[0, 0, 0, 1, 4, 1, 0xf4ecd8], [0, 3, 0, 5, 1, 1, 0xf4ecd8], [2.4, 0, 0, 1, 3.4, 1, 0xf4ecd8], [-2.4, 0, 0, 1, 3.4, 1, 0xf4ecd8]],
  pine: pine(0x2f6e58, 0xe8f2fb), pineG: pine(0x2b6650, 0x39806a), igloo: [[0, -2, 0, 10, 5, 10, 0xe8f4ff], [0, 3, 0, 7.6, 2.4, 7.6, 0xd6eaff], [0, 5.4, 0, 4, 1.2, 4, 0xe8f4ff], [0, -1, 6, 4, 3.6, 4, 0xd6eaff], [0, -1, 8.05, 2.2, 2.8, 0.2, 0x2f4a78]],
  icespike: [[0, -4, 0, 5, 14, 5, 0x9adcff, 0.2], [0.6, 10, 0, 3.2, 8, 3.2, 0xbfeaff, 0.3], [0.9, 18, 0, 1.5, 5, 1.5, 0xe6f8ff, 0.5], [3.2, -4, 1.4, 2.8, 10, 2.8, 0xaee4ff, 0.2]], snowman: [[0, -1, 0, 4, 3.4, 4, 0xf6fbff], [0, 2.4, 0, 3, 2.6, 3, 0xffffff], [0, 5, 0, 2.2, 2, 2.2, 0xf6fbff], [0, 5.6, 1.4, 0.4, 0.4, 1.2, 0xff8a2b], [0, 7, 0, 2, 1.8, 2, 0x2b2338]],
  icearch: [[-17, -48, 0, 8, 66, 9, 0x8fd0f5, 0.15], [17, -48, 0, 8, 66, 9, 0x8fd0f5, 0.15], [0, 15, 0, 42, 7, 10, 0xb4e4ff, 0.2], [0, 21.6, 0, 36, 2, 9, 0xffffff], [-8, 8, 0, 2, 8, 2, 0xd6f2ff, 0.4], [7, 9.5, 0, 2, 6.5, 2, 0xd6f2ff, 0.4]],
  mushR: mush(1, 0xe0365a, 0xffe9c8, 13), mushB: mush(1.5, 0x3f6df0, 0x9ff5ff, 26), mushP: mush(0.55, 0xa04df0, 0xffc8ff, 6), log: [[0, -1, 0, 4, 4, 14, 0x6b4a34], [0, -0.4, 7.1, 2.8, 2.8, 0.2, 0xd8b080], [0, 2.8, 2, 3, 0.6, 6, 0x4fae6a]], fern: [[0, -0.6, 0, 0.5, 2.6, 0.5, 0x2fbfa0, 0.3], [0.8, -0.6, 0.3, 0.5, 1.8, 0.5, 0x45d8b0, 0.3], [-0.7, -0.6, -0.4, 0.5, 2.0, 0.5, 0x25a88a, 0.3]], wisp: [[0, 0, 0, 1.6, 1.6, 1.6, 0x9ff5d0, 1]],
  mushgate: [[-16, -50, 0, 5, 64, 5, 0xf0dcc0], [16, -50, 0, 5, 64, 5, 0xf0dcc0], [0, 14, 0, 48, 5, 18, 0xe0365a, 0.25], [0, 19, 0, 34, 4, 13, 0xe0365a, 0.25], [-12, 19, 5, 5, 0.6, 5, 0xffe9c8, 1], [13, 19, 4, 4, 0.6, 4, 0xffe9c8, 1], [0, 23, 0, 6, 0.6, 6, 0xffe9c8, 1]],
  spire: [[0, -6, 0, 7, 20, 7, 0x3a3140], [1, 14, 0.6, 4.6, 10, 4.6, 0x463b4e], [1.4, 24, 0.8, 2.2, 6, 2.2, 0x55475e], [3.4, -6, 2, 3.4, 15, 3.4, 0x332a3a], [0, 5, 3.6, 0.8, 8, 0.2, 0xff6a1f, 1]], deadtree: [[0, -2, 0, 1.6, 10, 1.6, 0x2a2028], [1.6, 6, 0, 4, 1, 1, 0x2a2028, 0, [0, 0, 0.6]], [-1.6, 5, 0, 4, 1, 1, 0x2a2028, 0, [0, 0, -0.6]]], crystal: [[0, -2, 0, 2.6, 9, 2.6, 0xff8a3d, 0.8], [1.8, -2, 0.8, 1.6, 6, 1.6, 0xffb35c, 0.8], [-1.4, -2, 1, 1.4, 4.6, 1.4, 0xff5a2b, 0.8]],
  lavaarch: [[-17, -52, 0, 10, 70, 11, 0x3a3140], [17, -52, 0, 10, 70, 11, 0x332a3a], [0, 16, 0, 44, 9, 12, 0x3f3546], [0, 15.4, 0, 30, 0.8, 4, 0xff6a1f, 1], [-17, -4, 5.6, 1.4, 20, 0.3, 0xff6a1f, 1], [17, -8, 5.6, 1.4, 20, 0.3, 0xffa02b, 1]],
  towerA: tower(18, 62, 18, 0x2a2d55, 0xff3da6), towerB: tower(15, 88, 15, 0x33305e, 0x2de2ff), towerC: tower(22, 42, 18, 0x3a2a5a, 0xffd23b), towerD: tower(13, 108, 13, 0x23264a, 0x8b5cff), lamp: [[0, -2, 0, 0.6, 9, 0.6, 0x4a5070], [0, 7, 0, 2, 1, 2, 0xffe08a, 1]],
  holo: [[-17, -54, 0, 4, 74, 4, 0x2a2d55, 0.5], [17, -54, 0, 4, 74, 4, 0x2a2d55, 0.5], [0, 18, 0, 38, 9, 2, 0x1b1d3c], [0, 19, 1.2, 34, 1, 0.4, 0xff3da6, 1], [0, 25, 1.2, 34, 1, 0.4, 0x2de2ff, 1], [-8, 21, 1.2, 9, 3, 0.4, 0xffd23b, 1], [7, 21, 1.2, 14, 3, 0.4, 0x2de2ff, 1]],
  asteroid: [[0, 0, 0, 9, 7, 8, 0x7a6a96], [3, 1.4, 2, 6, 5, 6, 0x6a5a86], [-3.4, 1, -1, 5, 4, 5, 0x8a7aa8], [0, 7, 1, 3, 0.4, 3, 0x54466e]], planet: [[0, 0, 0, 16, 16, 16, 0xf0a050, 0.2], [0, -2, 0, 11, 20, 11, 0xe89040, 0.2], [0, 2, 0, 20, 12, 11, 0xffb868, 0.2], [0, 2, 0, 11, 12, 20, 0xffb868, 0.2], [0, 7.4, 0, 38, 0.8, 38, 0xffe0a0, 0.5, [0.35, 0, 0.2]]], starcrys: [[0, -3, 0, 3.4, 14, 3.4, 0x6fe8ff, 0.7], [2.6, -3, 1, 2, 9, 2, 0xc58bff, 0.7], [-2, -3, 1.4, 1.8, 7, 1.8, 0xff8be0, 0.7]], dome: [[0, -2, 0, 14, 7, 14, 0xdfe6f5], [0, 5, 0, 10, 4, 10, 0x7fe0ff, 0.5], [0, 9, 0, 6, 2, 6, 0x7fe0ff, 0.5], [0, 11, 0, 0.6, 7, 0.6, 0x9aa2b2]],
  portal: [[-17, -4, 0, 5, 20, 5, 0x5a4a86], [17, -4, 0, 5, 20, 5, 0x5a4a86], [0, 16, 0, 40, 4, 5, 0x5a4a86], [0, -8, 0, 40, 4, 5, 0x5a4a86], [-14.2, -4, 0, 0.6, 20, 3, 0x6fe8ff, 1], [14.2, -4, 0, 0.6, 20, 3, 0xff8be0, 1], [0, 15.4, 0, 28, 0.6, 3, 0xffd84a, 1]],
  cloud: [[0, 0, 0, 34, 8, 20, 0xffffff, 0.5001], [8, 5, 2, 20, 8, 14, 0xffffff, 0.5001], [-12, 2, 4, 18, 6, 14, 0xffffff, 0.5001]],
  ...PROPS2,
};
PROPS.cloud.forEach(b => (b[7] = 0.35));

// ---------------------------------------------------------------- hazards
export const HAZ = {
  hawk: [[0, -0.5, 0, 1.2, 1.0, 2.2, 0x8a5230], [0, 0.1, 1.2, 0.9, 0.8, 0.9, 0xf4eee0], [0, 0.2, 1.8, 0.3, 0.3, 0.5, 0xffb52e], ...mirror([[1.6, 0.1, 0, 2.2, 0.2, 1.2, 0x6e3e22], [3.1, 0.2, -0.2, 1.2, 0.16, 0.9, 0x4a2814], [0.46, 0.5, 1.4, 0.06, 0.2, 0.2, 0xff2a2a, 1]]), [0, -0.1, -1.6, 1.2, 0.16, 1.2, 0x4a2814]],
  cannonball: [[0, -1.2, 0, 2.4, 2.4, 2.4, 0x2b2b38], [0, -0.8, 0, 3, 1.6, 1.6, 0x353545], [0, 1.2, 0, 0.4, 0.8, 0.4, 0xffb52e, 1]],
  gummy: [[0, -1.6, 0, 2.6, 2.4, 1.8, 0xff4d6d, 0.4], [0, 0.6, 0.1, 2.2, 1.8, 1.8, 0xff6b86, 0.4], ...mirror([[0.8, 2.2, 0, 0.7, 0.7, 0.7, 0xff4d6d, 0.4], [1.5, -0.6, 0.4, 0.8, 0.8, 0.8, 0xff6b86, 0.4], [0.5, 1.4, 1.02, 0.3, 0.4, 0.1, 0x3a0a18]])],
  oni: [[0, -1.3, 0, 2.6, 2.8, 0.8, 0xe0412f, 0.3], ...mirror([[0.8, 1.4, 0, 0.5, 1.2, 0.5, 0xffd84a, 0.6], [0.6, 0.2, 0.45, 0.7, 0.4, 0.1, 0xffef9a, 1], [0.5, -1.2, 0.5, 0.3, 0.8, 0.2, 0xffffff]])],
  vulture: [[0, -0.5, 0, 1.2, 1.0, 2.0, 0x3d3140], [0, 0.2, 1.3, 0.6, 0.6, 1.1, 0xe89a8a], [0, 0.2, 2.0, 0.3, 0.3, 0.5, 0xffc44a], ...mirror([[1.7, 0.1, 0, 2.4, 0.2, 1.4, 0x32283a], [3.3, 0.2, -0.2, 1.2, 0.16, 1.0, 0x201828]])],
  snowball: [[0, -1.6, 0, 3.2, 3.2, 3.2, 0xf2f9ff, 0.2], [0, -1.1, 0, 4, 2.2, 2.2, 0xdceeff, 0.2]],
  moth: [[0, -0.6, 0, 0.8, 1.0, 2.0, 0x7a6a8a], ...mirror([[1.4, 0, 0.3, 2.0, 0.16, 1.8, 0x9ff5d0, 0.7], [1.1, 0, -0.9, 1.4, 0.14, 1.0, 0x5ed8b0, 0.7], [0.3, 0.4, 1.0, 0.3, 0.3, 0.2, 0xff4d8a, 1]])],
  fireball: [[0, -1.4, 0, 2.8, 2.8, 2.8, 0xff6a1f, 1], [0, -0.9, 0, 1.8, 3.8, 1.8, 0xffc83d, 1], [0, -2.8, 0, 1.4, 1.4, 1.4, 0xff3d13, 1]],
  drone: [[0, -0.6, 0, 2, 1, 2, 0x3a3f66], [0, -0.3, 1.05, 0.9, 0.5, 0.2, 0xff2d55, 1], ...mirror([[1.6, 0, 1.4, 1.8, 0.2, 1.8, 0x2de2ff, 0.8], [1.6, 0, -1.4, 1.8, 0.2, 1.8, 0x2de2ff, 0.8]])],
  meteor: [[0, -1.6, 0, 3.4, 3.2, 3.2, 0x6a5a86], [0.8, -1, 0.8, 2.6, 2.6, 2.6, 0x54466e], [0, -0.8, -2, 2, 2, 2, 0xff8be0, 1], [0, -0.4, -3.2, 1.2, 1.2, 1.2, 0x6fe8ff, 1]],
  ...HAZ2,
};
