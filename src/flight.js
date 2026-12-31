// Flight model: a three-degree-of-freedom point mass with real aerodynamics
// (lift from angle of attack, parasitic + induced drag, stall, ground effect,
// wind-relative airspeed) and a fly-by-wire layer that turns a thumbstick into
// bank and climb-angle demands. Turns happen only because lift is tilted.
import { Vector3, Matrix4 } from 'three';
import { clamp, damp, lerp, smooth, TAU } from './util.js';

export const GRAV = 14;
const K = 0.0374;            // ½ρS/m
const CLA = 5.2;             // lift slope per radian
const STALL = 0.30;          // rad, about 17°
const CD0 = 0.05, CD0_TUCK = 0.024, INDUCED = 0.06;
const UP = new Vector3(0, 1, 0);

/** Lift coefficient: linear, then a rounded break past the stall angle. */
export const liftCoef = a => {
  const s = Math.sign(a), m = Math.abs(a);
  return m <= STALL ? CLA * a : s * CLA * STALL * lerp(1, 0.55, smooth(STALL, STALL + 0.2, m));
};

const va = new Vector3(), fd = new Vector3(), r0 = new Vector3(), u0 = new Vector3(), acc = new Vector3(), w = new Vector3(), tmp = new Vector3();

export class Flight {
  constructor() {
    this.pos = new Vector3(); this.vel = new Vector3(0, 0, 30); this.prev = new Vector3();
    this.fwd = new Vector3(0, 0, 1); this.up = new Vector3(0, 1, 0); this.right = new Vector3(-1, 0, 0);
    this.up2 = { turn: 0, lungs: 0, speed: 0, rush: 0, fast: 0 };
    this.mat = new Matrix4();
    this.draft = 0; this.reset(this.pos, 0);
  }
  reset(pos, heading, speed = 28) {
    this.pos.copy(pos); this.prev.copy(pos);
    this.vel.set(Math.sin(heading) * speed, 0, Math.cos(heading) * speed);
    this.phi = 0; this.p = 0; this.alpha = 0.08; this.V = speed; this.gamma = 0; this.n = 1;
    this.energy = 1; this.tuck = 0; this.flapT = 0; this.flapCd = 0; this.flapPhase = 0; this.flapGap = 0;
    this.trick = null; this.trickAng = 0; this.rush = 0; this.stall = 0; this.boost = 0; this.alt = 20; this.flaps = 0; this.beta = 0; this.drop = 1; this.dive = 0; this.arm = 0; this.lowest = 99; this.lift = 0; this.draft = 0; this.pitchAng = 0; this.swoop = null;
    this.orient(UP);
  }
  get vmax() { return 49 + this.up2.fast * 1.5 + this.up2.speed * 1.6 + (this.rush > 0 ? 10 : 0); }

  flap() {
    if (this.flapCd > 0 || this.trick?.kind === 'loop') return false;
    const cost = 0.105 / (1 + this.up2.lungs * 0.16);
    if (this.energy < cost * 0.6) return false;
    this.energy = Math.max(0, this.energy - cost);
    this.flapT = 0.26; this.flapCd = 0.3; this.flapGap = 0; this.flaps++;
    return true;
  }
  startTrick(sx, sy) {
    if (this.trick) return null;
    if (Math.abs(sx) > 0.35 && Math.abs(sx) >= Math.abs(sy)) { this.trick = { kind: 'roll', t: 0, dir: Math.sign(sx) }; this.rollDir = this.trick.dir; return 'roll'; }
    if (sy < -0.35) { if (this.alt < 7) return null; this.trick = { kind: 'tumble', t: 0 }; return 'tumble'; }
    if (sy > 0.35 && this.V > 22) {
      const h = tmp.set(this.vel.x, 0, this.vel.z).normalize();
      this.trick = { kind: 'loop', th: this.gamma, th0: this.gamma, v0: Math.max(this.V, 32), y0: this.pos.y, h: h.clone() };
      return 'loop';
    }
    return null;
  }

  /** env: { ground(x,z), wind(pos,out), rough, assist } ; inp: { x, y, tuck } with x right, y up. */
  step(dt, inp, env) {
    this.prev.copy(this.pos);
    const agil = this.up2.turn;
    this.flapCd -= dt; this.flapT -= dt; this.flapGap += dt; this.boost = Math.max(0, this.boost - dt); this.rush = Math.max(0, this.rush - dt);
    this.energy = clamp(this.energy + dt * (this.flapGap > 0.5 ? 0.17 : 0.05) * (1 + this.up2.lungs * 0.12) + (this.rush > 0 ? dt : 0));
    this.tuck += ((inp.tuck ? 1 : 0) - this.tuck) * damp(9, dt);
    env.wind(this.pos, w); this.lift = w.y;
    this.alt = this.pos.y - env.ground(this.pos.x, this.pos.z);

    if (this.trick?.kind === 'loop') return this.stepLoop(dt);

    va.copy(this.vel).sub(w);
    const V = this.V = Math.max(4, va.length());
    fd.copy(va).divideScalar(V);
    r0.crossVectors(fd, UP); if (r0.lengthSq() < 1e-4) r0.copy(this.right); r0.normalize();
    u0.crossVectors(r0, fd);
    const gamma = this.gamma = Math.asin(clamp(fd.y, -1, 1));

    // --- lateral fly-by-wire: stick → bank, 2nd-order critically damped roll
    const sx = Math.sign(inp.x) * Math.pow(Math.abs(inp.x), 1.25);
    const phiT = sx * (1.19 + agil * 0.018);
    const wn = 7.4 + agil * 0.55;
    this.p += (wn * wn * (phiT - this.phi) - 2 * 0.86 * wn * this.p) * dt;
    // rough air: uneven gusts on the two wings roll the bird, and a stall drops one of them
    if (env.rough) { const t = this.air = (this.air || 0) + dt; this.p += dt * env.rough * (9 * Math.sin(t * 3.1 + this.pos.x * 0.05) * Math.sin(t * 1.3) + 5 * Math.sin(t * 7.7 + this.pos.z * 0.09)); }
    if (this.stall < 0.1) this.drop = this.phi < 0 ? -1 : 1; else this.p += this.drop * this.stall * 9 * dt;
    this.phi = clamp(this.phi + this.p * dt, -1.35, 1.35);
    // adverse yaw: rolling in drags the outer wing back, so the nose swings wide, then follows
    this.beta += (clamp(-this.p * 0.045 + (phiT - this.phi) * -0.05, -0.13, 0.13) - this.beta) * damp(7, dt);

    // --- longitudinal fly-by-wire: stick → climb angle, solved for the lift needed
    let gT = (inp.y >= 0 ? inp.y * 0.95 : inp.y * 1.1) - this.tuck * 0.42 * (1 - Math.max(0, inp.y));
    if (env.assist && inp.y > -0.55 && !inp.tuck) {
      // look-ahead terrain following keeps gentle flyers out of the dirt
      const t = 1.0, ax = this.pos.x + this.vel.x * t, az = this.pos.z + this.vel.z * t;
      const h = Math.max(env.ground(ax, az), env.ground(this.pos.x + this.vel.x * 0.5, this.pos.z + this.vel.z * 0.5));
      const want = Math.atan2(h + 6 - this.pos.y, V * t);
      if (want > gT) gT = Math.min(want, 0.85);
    }
    // cannot climb steeper than the airspeed can pay for
    gT = Math.min(gT, lerp(0.05, 1.05, smooth(15, 27, V)));
    const gRate = clamp((gT - gamma) * 3.4, -2.1, 2.1);
    const cphi = Math.max(0.33, Math.cos(this.phi));
    const need = (V * gRate + GRAV * Math.cos(gamma)) / cphi;
    const lk = K * lerp(1, 0.62, this.tuck) * (1 + 0.14 * smooth(7, 1, this.alt));
    const aCmd = need / (V * V * lk * CLA);
    this.stall += ((aCmd > STALL * 1.05 && V < 19 ? 1 : 0) - this.stall) * damp(6, dt);
    this.alpha += (clamp(aCmd, -0.16, STALL + 0.03) - this.alpha) * damp(13, dt);
    const Cl = liftCoef(this.alpha);
    const L = V * V * lk * Cl;
    this.n = L / GRAV;

    const cd = lerp(CD0, CD0_TUCK, this.tuck) + INDUCED * Cl * Cl * (1 - 0.35 * smooth(7, 1, this.alt));
    let D = V * V * K * (cd + this.beta * this.beta * 1.6) * (1 - 0.4 * this.draft);
    const over = V - this.vmax; if (over > 0) D += over * over * 0.5 + over * 2;

    // --- thrust: easy cruising paddle, flap strokes, boosts
    const cruise = 27.5 + this.up2.fast + this.up2.speed * 0.6;
    let T = 2.7 * clamp((cruise + 5 - V) / 6, 0, 1.6) * (1 - this.tuck);
    if (this.boost > 0) T += 9;
    if (this.rush > 0) T += 20;
    acc.set(0, -GRAV, 0).addScaledVector(fd, T - D);
    acc.addScaledVector(u0, L * Math.cos(this.phi)).addScaledVector(r0, L * Math.sin(this.phi));
    if (this.flapT > 0) {
      const s = Math.sin((1 - this.flapT / 0.26) * Math.PI) * 1.57;
      // a stroke does the same work at any speed, so it pushes harder when you are slow
      acc.addScaledVector(fd, 13 * s * clamp(29 / V, 0.75, 1.35)).addScaledVector(u0, 8 * s);
    }
    if (this.trick?.kind === 'tumble') {
      // a front somersault: wings in, nearly ballistic, spinning about the wing axis
      const k = this.trick; k.t += dt; const u = clamp(k.t / 0.72); this.pitchAng = TAU * (u * u * (3 - 2 * u)); acc.addScaledVector(u0, -L * 0.45).addScaledVector(UP, GRAV * 0.42);
      if (u >= 1) { this.trick = null; this.pitchAng = 0; this.done = 'tumble'; }
    } else if (this.trick) {
      const k = this.trick; k.t += dt;
      const u = clamp(k.t / 0.6); this.trickAng = k.dir * TAU * (u * u * (3 - 2 * u));
      acc.addScaledVector(r0, k.dir * 30 * Math.sin(u * Math.PI));
      if (u >= 1) { this.trick = null; this.trickAng = 0; this.done = 'roll'; }
    }
    // swoop: a real dive, then a pull-out that keeps the speed
    if (gamma < -0.3) { this.dive += dt; if (this.dive > 0.35 && V > 31) { this.arm = 1.5; this.lowest = Math.min(this.lowest, this.alt); } } else { this.dive = Math.max(0, this.dive - dt * 2); }
    if (this.arm > 0) { this.arm -= dt; this.lowest = Math.min(this.lowest, this.alt); if (gamma > 0.02 && V > 28 && !this.trick) { this.arm = 0; this.dive = 0; this.swoop = this.lowest; this.lowest = 99; } else if (this.arm <= 0) this.lowest = 99; }
    this.vel.addScaledVector(acc, dt);
    this.pos.addScaledVector(this.vel, dt);
    this.fwd.copy(fd).addScaledVector(u0, Math.tan(clamp(this.alpha, -0.2, 0.33))).addScaledVector(r0, -this.beta).normalize();
    tmp.copy(u0).multiplyScalar(Math.cos(this.phi + this.trickAng)).addScaledVector(r0, Math.sin(this.phi + this.trickAng));
    this.orient(tmp);
    if (this.pitchAng) { this.fwd.applyAxisAngle(this.right, -this.pitchAng); this.up.crossVectors(this.right, this.fwd).normalize(); tmp.copy(this.right).negate(); this.mat.makeBasis(tmp, this.up, this.fwd); }
  }

  /** Loop-the-loop: trades height for speed around a vertical circle. */
  stepLoop(dt) {
    const k = this.trick;
    const v2 = k.v0 * k.v0 - 2 * GRAV * 0.5 * (this.pos.y - k.y0);
    const V = this.V = Math.sqrt(Math.max(260, v2));
    k.th += dt * 3.0 * clamp(V / k.v0, 0.75, 1.1);
    this.phi *= 1 - damp(6, dt); this.p = 0;
    const c = Math.cos(k.th), s = Math.sin(k.th);
    this.fwd.copy(k.h).multiplyScalar(c).addScaledVector(UP, s);
    this.vel.copy(this.fwd).multiplyScalar(V);
    this.pos.addScaledVector(this.vel, dt);
    this.n = 3.2; this.gamma = Math.asin(clamp(s, -1, 1));
    tmp.copy(k.h).multiplyScalar(-s).addScaledVector(UP, c);
    this.orient(tmp);
    if (k.th >= k.th0 + TAU) { this.trick = null; this.done = 'loop'; }
  }

  orient(up) {
    this.right.crossVectors(this.fwd, up).normalize();
    this.up.crossVectors(this.right, this.fwd).normalize();
    tmp.copy(this.right).negate();
    this.mat.makeBasis(tmp, this.up, this.fwd);
  }
}
