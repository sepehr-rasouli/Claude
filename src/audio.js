// All sound is synthesised: a layered chiptune sequencer, wind, and effects.
import { RNG, clamp } from './util.js';
const mtof = m => 440 * Math.pow(2, (m - 69) / 12);
export class Audio {
  constructor() { this.music = 0.7; this.sfx = 0.9; this.layer = 0; }
  unlock() {
    if (this.c) { if (this.c.state === 'suspended' && !document.hidden) this.c.resume(); return; }
    const A = window.AudioContext || window.webkitAudioContext; if (!A) return;
    const c = this.c = new A(); this.out = c.createDynamicsCompressor(); this.out.connect(c.destination);
    this.mg = c.createGain(); this.sg = c.createGain(); this.mg.connect(this.out); this.sg.connect(this.out); this.setVol();
    const b = this.nb = c.createBuffer(1, c.sampleRate, c.sampleRate), d = b.getChannelData(0); for (let i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1;
    const n = c.createBufferSource(); n.buffer = b; n.loop = true; this.wf = c.createBiquadFilter(); this.wf.type = 'bandpass'; this.wf.Q.value = 0.8; this.wg = c.createGain(); this.wg.gain.value = 0; n.connect(this.wf).connect(this.wg).connect(this.sg); n.start();
    this.next = c.currentTime + 0.1; this.timer = setInterval(() => this.tick(), 60);
  }
  setVol() { if (this.mg) { this.mg.gain.value = this.music * 0.5; this.sg.gain.value = this.sfx; } }
  pause(p) { if (this.c) p ? this.c.suspend() : this.c.resume(); }
  windAt(v, on) { if (this.c) { const t = this.c.currentTime; this.wg.gain.setTargetAtTime(on ? clamp((v - 18) / 55) * 0.22 : 0, t, 0.15); this.wf.frequency.setTargetAtTime(280 + v * 17, t, 0.15); } }
  tone(f, d, { t = 'square', v = 0.12, to = 0, at = 0, g = this.sg, a = 0.004 } = {}) {
    const c = this.c; if (!c) return; const s = c.currentTime + at, o = c.createOscillator(), e = c.createGain(); o.type = t; o.frequency.setValueAtTime(f, s); if (to) o.frequency.exponentialRampToValueAtTime(Math.max(20, to), s + d);
    e.gain.setValueAtTime(0.0001, s); e.gain.linearRampToValueAtTime(v, s + a); e.gain.exponentialRampToValueAtTime(0.0008, s + d); o.connect(e).connect(g); o.start(s); o.stop(s + d + 0.02);
  }
  noise(d, { f = 1000, to = 0, v = 0.2, q = 1, at = 0, type = 'bandpass', g = this.sg } = {}) {
    const c = this.c; if (!c) return; const s = c.currentTime + at, n = c.createBufferSource(), fl = c.createBiquadFilter(), e = c.createGain(); n.buffer = this.nb; fl.type = type; fl.Q.value = q; fl.frequency.setValueAtTime(f, s); if (to) fl.frequency.exponentialRampToValueAtTime(to, s + d);
    e.gain.setValueAtTime(v, s); e.gain.exponentialRampToValueAtTime(0.0008, s + d); n.connect(fl).connect(e).connect(g); n.start(s, Math.random() * 0.5); n.stop(s + d + 0.02);
  }
  // --- effects. Pitches follow the song's scale so play always sounds in key.
  deg(n) { const S = this.song || { root: 60, scale: [0, 2, 4, 5, 7, 9, 11] }, k = S.scale.length; return S.root + 12 * Math.floor(n / k) + S.scale[((n % k) + k) % k]; }
  flap() { this.noise(0.16, { f: 520, to: 190, v: 0.34, q: 0.9 }); }
  collect(n) { const m = this.deg(Math.min(n, 15) + 5); this.tone(mtof(m + 12), 0.1, { v: 0.09 }); this.tone(mtof(m + 19), 0.14, { v: 0.05, at: 0.04, t: 'triangle' }); }
  trio(k = 1) { [0, 2, 4, 7, 9].forEach((d, i) => { this.tone(mtof(this.deg(d + k) + 12), 0.26, { v: 0.09, at: i * 0.05 }); this.tone(mtof(this.deg(d + k)), 0.3, { v: 0.07, at: i * 0.05, t: 'triangle' }); }); this.noise(0.4, { f: 5000, to: 9000, v: 0.05, at: 0.1 }); }
  gate(perf) { this.tone(mtof(this.deg(4) + 12), 0.12, { v: 0.09 }); this.tone(mtof(this.deg(7) + 12), 0.24, { v: 0.09, at: 0.07 }); if (perf) this.tone(mtof(this.deg(11) + 12), 0.4, { v: 0.1, at: 0.14 }); this.noise(0.3, { f: 900, to: 3000, v: 0.12 }); }
  near() { this.noise(0.22, { f: 2600, to: 700, v: 0.2, q: 2 }); }
  hit() { this.noise(0.3, { f: 300, to: 80, v: 0.6, q: 0.6, type: 'lowpass' }); this.squawk(); }
  squawk() { this.tone(820, 0.09, { t: 'sawtooth', v: 0.1, to: 1250 }); this.tone(1200, 0.22, { t: 'sawtooth', v: 0.1, to: 520, at: 0.09 }); }
  cluck() { this.tone(520, 0.05, { t: 'sawtooth', v: 0.08, to: 760 }); this.tone(560, 0.05, { t: 'sawtooth', v: 0.08, to: 800, at: 0.11 }); this.tone(620, 0.16, { t: 'sawtooth', v: 0.09, to: 980, at: 0.22 }); }
  splash() { this.noise(0.35, { f: 1500, to: 500, v: 0.24, q: 0.5 }); }
  egg() { this.tone(900, 0.28, { t: 'sine', v: 0.16, to: 260 }); }
  bounce(k) { this.tone(130 * (1 + k * 0.2), 0.3, { t: 'triangle', v: 0.2, to: 420 * (1 + k * 0.2) }); this.tone(mtof(this.deg(k * 2) + 12), 0.2, { v: 0.07, at: 0.05 }); }
  popB(k) { this.noise(0.09, { f: 2400, to: 500, v: 0.3 }); this.tone(mtof(this.deg(k + 1) + 12), 0.14, { v: 0.08 }); }
  boom() { this.noise(0.5, { f: 700, to: 60, v: 0.55, q: 0.5, type: 'lowpass' }); this.tone(170, 0.35, { t: 'square', v: 0.1, to: 45 }); }
  rush() { this.tone(160, 0.6, { t: 'sawtooth', v: 0.14, to: 1300 }); this.noise(0.8, { f: 500, to: 5000, v: 0.25 }); }
  power() { [0, 4, 7, 11].forEach((d, i) => this.tone(mtof(this.deg(d) + 12), 0.12, { v: 0.09, at: i * 0.055 })); }
  peep() { [0, 0.09].forEach(a => this.tone(2100, 0.07, { t: 'triangle', v: 0.16, to: 2700, at: a })); }
  trick() { this.noise(0.5, { f: 500, to: 2400, v: 0.24, q: 1.4 }); }
  swoop() { this.noise(0.6, { f: 400, to: 3200, v: 0.26, q: 1.2 }); this.tone(mtof(this.deg(4)), 0.4, { t: 'triangle', v: 0.12, to: mtof(this.deg(11)) }); }
  honk() { [0, 0.16, 0.4].forEach((q, i) => this.tone(330 + i * 25, 0.13, { t: 'sawtooth', v: 0.05, to: 255, at: q })); }
  tick() { this.sched(); }
  beep(hi) { this.tone(hi ? 990 : 660, hi ? 0.35 : 0.12, { v: 0.12 }); }
  ui() { this.tone(720, 0.05, { v: 0.07, to: 940 }); }
  no() { this.tone(210, 0.16, { v: 0.09, to: 150 }); }
  star(i) { [0, 4, 7].forEach((d, k) => this.tone(mtof(this.deg(d + i * 2) + 12), 0.4, { v: 0.09, at: k * 0.045 })); this.noise(0.3, { f: 6000, v: 0.05 }); }
  coin() { this.tone(1320, 0.05, { v: 0.05 }); this.tone(1760, 0.09, { v: 0.05, at: 0.04 }); }
  win() { [[0, 0], [2, 0.12], [4, 0.24], [7, 0.36], [4, 0.52], [7, 0.64]].forEach(([d, a]) => { this.tone(mtof(this.deg(d) + 12), 0.34, { v: 0.11, at: a }); this.tone(mtof(this.deg(d - 7) + 12), 0.34, { v: 0.09, at: a, t: 'triangle' }); }); setTimeout(() => this.cluck(), 900); }
  lose() { [4, 3, 1, 0].forEach((d, i) => this.tone(mtof(this.deg(d)), 0.32, { v: 0.1, at: i * 0.17, t: 'triangle' })); }
  // --- music
  play(land, seed = 1) {
    const S = land.music, r = RNG(seed * 31 + S.root), mel = [];
    const motif = k => { const o = []; let n = r.int(0, 4) + 4; for (let i = 0; i < 16; i++) { const strong = i % 4 === 0; if (r() < (strong ? 0.9 : i % 2 ? 0.22 : 0.62)) { n += r.pick([-2, -1, -1, 0, 1, 1, 2, k ? 3 : 1]); n = clamp(n, 2, 12); o.push(strong ? n - (n % 2) : n); } else o.push(null); } return o; };
    const a = motif(0), b = motif(1), c = a.map((x, i) => (i > 9 && x != null ? x + 1 : x)); mel.push(a, b, a, c, b, motif(1), a, c);
    this.song = S; this.mel = mel; this.step = 0;
  }
  sched() {
    const c = this.c; if (!c || c.state !== 'running' || !this.song || this.music <= 0) return; const S = this.song, sp = 60 / S.bpm / 4; if (this.next < c.currentTime) this.next = c.currentTime + 0.02;
    while (this.next < c.currentTime + 0.16) {
      const st = this.step++, i = st % 16, bar = Math.floor(st / 16), ch = S.prog[bar % S.prog.length], at = this.next - c.currentTime, g = this.mg, sec = Math.floor(bar / 8) % 4, L = this.layer;
      const n = this.mel[bar % 8][i]; if (n != null && !(sec === 3 && L < 1)) this.tone(mtof(this.deg(n + ch) + (sec === 1 ? 12 : 0)), sp * 2.4, { t: S.wave, v: S.wave === 'triangle' ? 0.2 : 0.075, at, g });
      if ([0, 3, 6, 8, 11, 14].includes(i)) this.tone(mtof(this.deg(ch) - 24 + (i === 6 || i === 14 ? 12 : 0)), sp * 1.8, { t: 'triangle', v: 0.3, at, g });
      if (i % 2 === 0) this.tone(mtof(this.deg(ch + [0, 2, 4, 2][(i / 2) % 4])), sp * 1.1, { t: 'square', v: 0.028 + L * 0.012, at, g });
      if (i % 8 === 0) { this.tone(140, 0.12, { t: 'sine', v: 0.5, to: 45, at, g }); } if (i % 8 === 4) this.noise(0.12, { f: 1800, v: 0.2, q: 0.6, at, g });
      if (L > 0 ? 1 : i % 2 === 0) this.noise(0.035, { f: 8500, v: i % 4 === 2 ? 0.1 : 0.05, type: 'highpass', at, g });
      if (L > 1 && i % 4 === 2) this.tone(mtof(this.deg(ch + 7) + 12), sp, { v: 0.04, at, g });
      this.next += sp;
    }
  }
}
