// Pixel renderer: the 3D world is drawn into a tiny target, outlined from depth,
// dithered to a limited palette, and scaled up with hard pixels.
import * as THREE from 'three';
import { hex, clamp, TAU } from './util.js';
THREE.ColorManagement.enabled = false;

const v3 = c => { const h = hex(c); return new THREE.Vector3(h[0] / 255, h[1] / 255, h[2] / 255); };
export const U = {
  uSun: { value: new THREE.Vector3(0.5, 0.7, 0.4).normalize() }, uSunC: { value: new THREE.Vector3(1, 1, 1) },
  uAmb: { value: new THREE.Vector3(0.5, 0.5, 0.6) }, uGnd: { value: new THREE.Vector3(0.3, 0.3, 0.3) },
  uFog: { value: new THREE.Vector3(0.7, 0.8, 1) }, uFogD: { value: 1 / 620 }, uTime: { value: 0 },
  uSky: { value: new THREE.Vector3() }, uHill: { value: new THREE.Vector3() }, uNight: { value: 0 }, uFx: { value: 0 },
  uDay: { value: new THREE.Vector3(1, 1, 1) }, uCl: { value: 0 }, uSh: { value: new THREE.Vector4(0, 0, 1.6, 0) }, uShY: { value: 0 },
};
export function setMood(L) {
  U.uSun.value.set(...L.sun).normalize(); U.uSunC.value.copy(v3(L.sunC)).multiplyScalar(L.sunI ?? 0.75);
  U.uAmb.value.copy(v3(L.amb)); U.uGnd.value.copy(v3(L.gnd)); U.uFog.value.copy(v3(L.hor)); U.uFogD.value = 1 / (L.vis || 620);
  U.uSky.value.copy(v3(L.sky)); U.uHill.value.copy(v3(L.hill)); U.uNight.value = L.night || 0; U.uFx.value = L.fx || 0;
}

/** Time of day, 0 noon, 0.25 golden hour, 0.5 midnight, 0.75 dawn. Lands that are always dark only breathe a little. */
const DAY = [[0, 1, 1, 1, 0x000000, 0x000000, 0, 0], [0.12, 1.02, 0.97, 0.9, 0x5a90e0, 0xffe0b0, 0.3, 0], [0.25, 1.06, 0.84, 0.68, 0x4a4f9c, 0xff9a5c, 0.72, 0.12], [0.36, 0.62, 0.58, 0.82, 0x1c1a4c, 0x8a5a8c, 0.88, 0.6], [0.5, 0.46, 0.54, 0.86, 0x0b1138, 0x30457e, 0.92, 0.95], [0.64, 0.56, 0.58, 0.86, 0x1a1f58, 0x5a5a94, 0.9, 0.7], [0.75, 0.98, 0.84, 0.86, 0x6a78c8, 0xffb8a8, 0.66, 0.15], [0.88, 1, 0.96, 0.95, 0x6aa0e8, 0xffe6d0, 0.3, 0], [1, 1, 1, 1, 0, 0, 0, 0]];
const vA = new THREE.Vector3();
export function setDay(L, day) {
  const d = ((day % 1) + 1) % 1, dark = (L.night || 0) > 0.3; let i = 0; while (DAY[i + 1][0] < d) i++; const A = DAY[i], B = DAY[i + 1], t = (d - A[0]) / (B[0] - A[0]), mx = k => A[k] + (B[k] - A[k]) * t;
  if (dark) { const q = 1.1 + 0.08 * Math.cos(d * TAU); U.uDay.value.set(q, q, q + 0.02); U.uCl.value = 0; return; }
  U.uDay.value.set(mx(1), mx(2), mx(3)); const c0 = A[4] ? v3(A[4]) : v3(L.sky), c1 = B[4] ? v3(B[4]) : v3(L.sky), h0 = A[5] ? v3(A[5]) : v3(L.hor), h1 = B[5] ? v3(B[5]) : v3(L.hor), m = mx(6);
  U.uSky.value.copy(v3(L.sky)).lerp(vA.copy(c0).lerp(c1, t), m); U.uFog.value.copy(v3(L.hor)).lerp(vA.copy(h0).lerp(h1, t), m); U.uHill.value.copy(v3(L.hill)).multiply(U.uDay.value); U.uNight.value = Math.max(L.night || 0, mx(7)); U.uCl.value = 0.2 * (1 - mx(7));
}

const HASH = `
float h2(vec2 p){p=fract(p*vec2(123.34,456.21));p+=dot(p,p+45.32);return fract(p.x*p.y);}
float h3(vec3 p){p=fract(p*vec3(123.34,456.21,289.13));p+=dot(p,p.yzx+45.32);return fract((p.x+p.y)*p.z);}
float vn(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h2(i),h2(i+vec2(1,0)),f.x),mix(h2(i+vec2(0,1)),h2(i+vec2(1,1)),f.x),f.y);}`;
const FOG = `uniform vec3 uFog;uniform float uFogD;
vec3 fog(vec3 c,vec3 w){float d=length(w-cameraPosition)*uFogD;return mix(c,uFog,1.-exp(-d*d*1.35));}`;

/** Lit, vertex-coloured material used by every model. Grey vertices take the instance tint. */
export function modelMat(opt = {}) {
  // flap: [start of wing, beats per second x 2pi, height]; sway: how far tops lean in the wind; spin: [z of the blades, hub height]
  const mv = (opt.flap ? `{float w=max(abs(p.x)-${opt.flap[0].toFixed(2)},0.),a=uTime*${opt.flap[1].toFixed(1)}+ph;p.y+=w*(sin(a)*.8+.12)*${opt.flap[2].toFixed(2)};p.x-=sign(p.x)*w*(.5-.5*cos(a*2.))*.12;}` : '')
    + (opt.sway ? `{float k=max(p.y-${(opt.root ?? 2).toFixed(1)},0.)*${opt.sway.toFixed(3)};p.x+=k*(sin(uTime*1.25+ph)+.4*sin(uTime*2.9+ph*1.7+p.y*.2));p.z+=k*.7*cos(uTime*1.05+ph);}` : '')
    + (opt.spin ? `if(p.z>${opt.spin[0].toFixed(1)}){float a=uTime*.9+ph,c=cos(a),s=sin(a);vec2 q=p.xy-vec2(0.,${opt.spin[1].toFixed(1)});p.xy=vec2(q.x*c-q.y*s,q.x*s+q.y*c)+vec2(0.,${opt.spin[1].toFixed(1)});n.xy=vec2(n.x*c-n.y*s,n.x*s+n.y*c);}` : '');
  return new THREE.ShaderMaterial({
    uniforms: { ...U, uTint: { value: new THREE.Vector3(1, 1, 1) }, uFlash: { value: 0 }, uAlpha: { value: 1 } },
    vertexShader: `attribute vec4 aCol;varying vec3 vC,vW,vN,vL;varying float vG;uniform vec3 uTint;uniform float uTime;
    void main(){float ph=0.;
    #ifdef USE_INSTANCING
    ph=instanceMatrix[3].x*.07+instanceMatrix[3].z*.05;
    #endif
    vec4 p=vec4(position,1.);vec3 n=normal;vL=position-normal*.02;
    ${mv}
    vec3 t=uTint;
    #ifdef USE_INSTANCING
    p=instanceMatrix*p;n=mat3(instanceMatrix)*n;
    #endif
    #ifdef USE_INSTANCING_COLOR
    t*=instanceColor;
    #endif
    float g=step(max(abs(aCol.r-aCol.g),abs(aCol.g-aCol.b)),.012);
    vC=aCol.rgb*mix(vec3(1.),t,g);vG=aCol.a;vec4 w=modelMatrix*p;vW=w.xyz;vN=normalize(mat3(modelMatrix)*n);gl_Position=projectionMatrix*viewMatrix*w;}`,
    fragmentShader: `varying vec3 vC,vW,vN,vL;varying float vG;uniform vec3 uSun,uSunC,uAmb,uGnd,uDay;uniform float uFlash,uAlpha,uTime;${HASH}${FOG}
    void main(){${opt.near ? `float cd=length(vW-cameraPosition);if(cd<9.){vec2 g=mod(floor(gl_FragCoord.xy),2.);if((g.x==g.y?g.x*.25:.5+g.x*.25)+.12>(cd-2.5)/6.5)discard;}` : ''}float d=max(dot(vN,uSun),0.);d=floor(d*4.+.5)/4.;
    vec3 l=(mix(uGnd,uAmb,vN.y*.5+.5)+uSunC*d)*uDay;
    float n=h3(floor(vL*${(opt.px || 2.2).toFixed(1)}));
    vec3 c=vC*(l*(.93+.14*n));
    if(vG>.4&&vG<.6){vec3 q=vL/vec3(3.,4.,3.);vec3 i=floor(q),f=fract(q);float on=step(.52,h3(i+.5));
      float a=step(.22,f.y)*step(f.y,.8)*step(.2,abs(vN.x)>.5?f.z:f.x)*step(abs(vN.x)>.5?f.z:f.x,.82);
      if(vN.y<.5)c=mix(c,mix(vec3(.12,.13,.3),mix(vec3(1.,.82,.45),vec3(.35,.95,1.),step(.72,h3(i+9.5))),on),a);}
    else c=mix(c,vC*1.12,vG);
    c=mix(c,vec3(1.),uFlash);gl_FragColor=vec4(fog(c,vW),uAlpha);}`,
    ...opt.mat,
  });
}

/** Terrain: lighting is baked to vertices, the fragment adds pixel grain, turf fringes and strata. */
export function terrainMat(strata = 0.1) {
  return new THREE.ShaderMaterial({
    uniforms: { ...U, uStr: { value: strata } },
    vertexShader: `attribute vec4 aCol,aTop;attribute float aD;varying vec3 vC,vT,vW;varying float vD,vA;
    void main(){vC=aCol.rgb;vT=aTop.rgb;vD=aD;vA=aCol.a;vW=position;gl_Position=projectionMatrix*viewMatrix*vec4(position,1.);}`,
    fragmentShader: `varying vec3 vC,vT,vW;varying float vD,vA;uniform vec4 uSh;uniform vec3 uDay;uniform float uShY,uStr,uCl,uTime;${HASH}${FOG}
    void main(){float dist=length(vW-cameraPosition);
    vec3 q=floor(vW*1.0+.001);float n=h3(q);float nn=vn(floor(vW.xz)*.07);
    vec3 c=vC;
    if(vD>=0.){float fr=1.1+2.*h2(floor(vec2(vW.x+vW.z,vW.x-vW.z)*.8));
      float s=h2(vec2(floor(vW.y*.33),3.));c*=1.-uStr*.5+uStr*s*1.6;if(vD<fr)c=vT*.93;}
    else c*=.93+.14*floor(nn*4.)/3.;
    c*=1.+(n-.5)*.17*smoothstep(330.,40.,dist);c*=vA;
    if(uCl>.01)c*=1.-uCl*floor(smoothstep(.5,.66,vn(floor(vW.xz)*.0075+uTime*vec2(.02,.013)))*4.)/4.;c*=uDay;
    vec2 e=abs(floor(vW.xz*2.)/2.+.25-uSh.xy);if(vW.y<uShY&&length(e)<uSh.z)c*=1.-uSh.w;
    gl_FragColor=vec4(fog(c,vW),1.);}`,
  });
}

/** Sea, lava, soda, ice or star-cloud: one shader, three colours, shoreline foam from the height map. */
export function seaMat(tex, size) {
  return new THREE.ShaderMaterial({
    uniforms: { ...U, uA: { value: new THREE.Vector3() }, uB: { value: new THREE.Vector3() }, uC: { value: new THREE.Vector3() }, uGlow: { value: 0 }, uSpd: { value: 1 }, tH: { value: tex }, uSize: { value: size } },
    vertexShader: `varying vec3 vW;void main(){vec4 w=modelMatrix*vec4(position,1.);vW=w.xyz;gl_Position=projectionMatrix*viewMatrix*w;}`,
    fragmentShader: `varying vec3 vW;uniform vec3 uA,uB,uC,uSunC,uAmb,uDay;uniform float uTime,uGlow,uSize,uSpd;uniform sampler2D tH;uniform vec4 uSh;${HASH}${FOG}
    void main(){float dist=length(vW-cameraPosition);vec2 p=floor(vW.xz/1.5)*1.5;float t=floor(uTime*8.)/8.*uSpd;
    float a=vn(p*.045+vec2(t*.22,t*.1)),b=vn(p*.11-vec2(t*.3,-t*.12));float k=a*.6+b*.4;
    vec3 c=mix(uA,uB,floor(smoothstep(.25,.75,k)*4.)/4.);
    float fade=smoothstep(700.,60.,dist);
    c=mix(c,uC,step(.70,k)*step(.5,b)*fade*.85);
    vec2 uv=vW.xz/uSize+.5;float h=0.;if(uv.x>0.&&uv.x<1.&&uv.y>0.&&uv.y<1.)h=texture2D(tH,uv).r;
    float shore=smoothstep(.02,.98,h);c=mix(c,mix(uB,uC,.5),shore*.55);
    if(shore>.5+.22*sin(t*2.2+vW.x*.05)+.2*b)c=mix(c,uC,.8);
    c*=mix(min(uAmb+uSunC*.75,vec3(1.15)),vec3(1.08),uGlow)*mix(uDay,vec3(1.),uGlow);
    if(length(p-uSh.xy)<uSh.z+.4)c*=1.-uSh.w*.7;
    gl_FragColor=vec4(fog(c,vW),1.);}`,
  });
}

function skyMesh() {
  const m = new THREE.Mesh(new THREE.SphereGeometry(1000, 24, 16), new THREE.ShaderMaterial({
    uniforms: U, side: THREE.BackSide, depthWrite: false,
    vertexShader: `varying vec3 vD;void main(){vD=position;gl_Position=projectionMatrix*viewMatrix*modelMatrix*vec4(position,1.);}`,
    fragmentShader: `varying vec3 vD;uniform vec3 uSky,uFog,uHill,uSun,uSunC;uniform float uNight,uTime,uFx;${HASH}
    void main(){vec3 d=normalize(vD);float y=max(d.y,0.);
    float k=pow(clamp(y*1.55,0.,1.),.62);float bd=k*14.;float fr=fract(bd);
    k=(floor(bd)+step(mod(floor(gl_FragCoord.x)+floor(gl_FragCoord.y),2.)*.4+.3,fr))/14.;
    vec3 c=mix(uFog,uSky,clamp(k,0.,1.));
    vec3 s=uSun;vec3 a=normalize(cross(s,vec3(0,1,0))),b=cross(a,s);vec2 q=vec2(dot(d,a),dot(d,b));
    if(dot(d,s)>0.){vec2 g=floor(q*90.)/90.;float r=length(g);vec3 sc=mix(vec3(1.,.97,.8),vec3(.93,.95,1.),uNight);
      c+=uSunC*.28*floor(max(0.,1.-r*2.4)*5.)/5.*(1.-uNight*.6);if(r<.085)c=sc;if(uNight>.5&&length(g-vec2(.035,.02))<.07)c=mix(uSky,sc,.12);}
    vec2 az=vec2(atan(d.x,d.z),asin(d.y));
    if(uNight>.1){vec2 g=floor(az*110.);float r=h2(g);if(r>.985&&y>.04)c+=vec3(.9)*uNight*(.4+.6*step(.3,fract(r*91.+uTime*.35)));}
    if(uFx>.5&&uFx<1.5){float w=vn(vec2(az.x*3.+uTime*.05,1.))*.35+.28;float v=smoothstep(.2,.0,abs(d.y-w))*vn(vec2(floor(az.x*60.)*.3,uTime*.4));c+=mix(vec3(.1,.9,.6),vec3(.6,.3,1.),clamp((d.y-w)*4.+.5,0.,1.))*floor(v*5.)/5.*.6;}
    if(uFx>1.5){float v=vn(az*vec2(2.,4.)+3.)*vn(az*vec2(5.,7.)-uTime*.01);c+=mix(vec3(.9,.2,.7),vec3(.2,.5,1.),vn(az*3.))*floor(v*7.)/7.*.6;}
    float x=floor(az.x*140.)/140.;float ridge=.015+.085*vn(vec2(x*5.+9.,2.))+.03*vn(vec2(x*17.,7.));
    float r2=.01+.05*vn(vec2(x*9.-4.,5.))+.02*vn(vec2(x*31.,1.));
    if(d.y<ridge)c=mix(uFog,uHill,.34);if(d.y<r2)c=mix(uFog,uHill,.55);
    if(d.y<.03)c=mix(uFog,c,smoothstep(-.012,.03,d.y));
    gl_FragColor=vec4(c,1.);}`,
  }));
  m.renderOrder = -10; m.frustumCulled = false; return m;
}

/** Build a geometry from boxes [x, yBottom, z, w, h, d, colour, glow, [rx,ry,rz]]. */
const FACES = [[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1]];
export function boxGeo(boxes) {
  const n = boxes.length * 24, pos = new Float32Array(n * 3), nor = new Float32Array(n * 3), col = new Uint8Array(n * 4), idx = [];
  let i = 0; const v = new THREE.Vector3(), nn = new THREE.Vector3(), e = new THREE.Euler();
  for (const [x, y, z, w, h, d, c, g = 0, rot] of boxes) {
    const C = hex(c); if (rot) e.set(...rot);
    for (const f of FACES) {
      const b = i, ax = f[0] ? 0 : f[1] ? 1 : 2, s = f[ax];
      for (const [p, q] of [[-1, -1], [1, -1], [1, 1], [-1, 1]]) {
        const o = [0, 0, 0]; o[ax] = s; o[(ax + 1) % 3] = p * s; o[(ax + 2) % 3] = q;
        v.set(o[0] * w / 2, o[1] * h / 2, o[2] * d / 2); nn.set(...f);
        if (rot) { v.applyEuler(e); nn.applyEuler(e); }
        pos.set([v.x + x, v.y + y + h / 2, v.z + z], i * 3); nor.set([nn.x, nn.y, nn.z], i * 3); col.set([...C, g * 255], i * 4); i++;
      }
      idx.push(b, b + 1, b + 2, b, b + 2, b + 3);
    }
  }
  const G = new THREE.BufferGeometry();
  G.setAttribute('position', new THREE.BufferAttribute(pos, 3)); G.setAttribute('normal', new THREE.BufferAttribute(nor, 3));
  G.setAttribute('aCol', new THREE.BufferAttribute(col, 4, true)); G.setIndex(idx);
  G.computeBoundingSphere(); G.userData.boxes = boxes; return G;
}

const HIDE = new THREE.Matrix4().makeScale(0, 0, 0);
export { HIDE };

/** Cube particle pool. */
export class Particles {
  constructor(max = 420) {
    this.max = max; this.i = 0; this.list = Array.from({ length: max }, () => ({ life: 0, p: new THREE.Vector3(), v: new THREE.Vector3() }));
    this.mesh = new THREE.InstancedMesh(boxGeo([[0, -0.5, 0, 1, 1, 1, 0xffffff]]), modelMat({ px: 0.5 }), max);
    this.mesh.setColorAt(0, new THREE.Color(1, 1, 1)); this.mesh.frustumCulled = false; this.m = new THREE.Matrix4(); this.q = new THREE.Quaternion(); this.e = new THREE.Euler(); this.s = new THREE.Vector3(); this.c = new THREE.Color();
  }
  add(x, y, z, vx, vy, vz, size, life, color, grav = 0, drag = 1) {
    const o = this.list[this.i]; o.p.set(x, y, z); o.v.set(vx, vy, vz); o.size = size; o.life = o.max = life; o.g = grav; o.drag = drag; o.spin = Math.random() * 6;
    const h = hex(color); this.mesh.setColorAt(this.i, this.c.setRGB(h[0] / 255, h[1] / 255, h[2] / 255)); this.mesh.instanceColor.needsUpdate = true;
    this.i = (this.i + 1) % this.max;
  }
  burst(p, n, speed, size, life, colors, grav = 0, base) {
    for (let i = 0; i < n; i++) {
      const a = Math.random() * TAU, b = Math.random() * 2 - 1, r = Math.sqrt(1 - b * b), s = speed * (0.4 + Math.random() * 0.8);
      this.add(p.x, p.y, p.z, Math.cos(a) * r * s + (base ? base.x * 0.7 : 0), b * s + (base ? base.y * 0.7 : 0), Math.sin(a) * r * s + (base ? base.z * 0.7 : 0),
        size * (0.6 + Math.random() * 0.8), life * (0.6 + Math.random() * 0.7), colors[i % colors.length], grav, 1.6);
    }
  }
  update(dt, eye) {
    for (let i = 0; i < this.max; i++) {
      const o = this.list[i];
      if (o.life <= 0) { if (!o.off) { this.mesh.setMatrixAt(i, HIDE); o.off = true; } continue; }
      o.off = false; o.life -= dt; o.v.y -= o.g * dt; o.v.multiplyScalar(Math.max(0, 1 - o.drag * dt)); o.p.addScaledVector(o.v, dt); o.spin += dt * 5;
      const s = o.size * clamp(o.life / o.max * 1.8) * clamp((o.p.distanceTo(eye) - 2) / 14, 0, 1); // shrink near the lens so bursts never hide the view
      this.q.setFromEuler(this.e.set(o.spin, o.spin * 0.7, 0));
      this.mesh.setMatrixAt(i, this.m.compose(o.p, this.q, this.s.set(s, s, s)));
    }
    this.mesh.instanceMatrix.needsUpdate = true;
  }
}

/** Wing-tip vapour ribbon. */
export class Ribbon {
  constructor(n = 26) {
    this.n = n; this.pts = []; const g = this.g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.BufferAttribute(new Float32Array(n * 6), 3)); g.setAttribute('a', new THREE.BufferAttribute(new Float32Array(n * 2), 1)); g.setAttribute('col', new THREE.BufferAttribute(new Uint8Array(n * 6), 3, true));
    const ix = []; for (let i = 0; i < n - 1; i++) { const k = i * 2; ix.push(k, k + 1, k + 2, k + 1, k + 3, k + 2); } g.setIndex(ix);
    this.mat = new THREE.ShaderMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide, uniforms: { c: { value: new THREE.Vector3(1, 1, 1) } }, vertexShader: 'attribute float a;attribute vec3 col;varying float v;varying vec3 k;void main(){v=a;k=col;gl_Position=projectionMatrix*viewMatrix*vec4(position,1.);}', fragmentShader: 'varying float v;varying vec3 k;uniform vec3 c;void main(){if(v<.03)discard;gl_FragColor=vec4(c*k,floor(v*5.)/5.);}' });
    this.mesh = new THREE.Mesh(g, this.mat); this.mesh.frustumCulled = false;
  }
  clear() { this.pts.length = 0; }
  push(p, up, a, c = [255, 255, 255]) { this.pts.unshift([p.x, p.y, p.z, up.x * 0.13, up.y * 0.13, up.z * 0.13, a, c]); if (this.pts.length > this.n) this.pts.pop(); }
  update() {
    const P = this.g.attributes.position.array, A = this.g.attributes.a.array, K = this.g.attributes.col.array, last = this.pts.length - 1;
    for (let i = 0; i < this.n; i++) {
      const q = this.pts[Math.min(i, last)]; if (!q) { A[i * 2] = A[i * 2 + 1] = 0; continue; }
      P.set([q[0] + q[3], q[1] + q[4], q[2] + q[5], q[0] - q[3], q[1] - q[4], q[2] - q[5]], i * 6); A[i * 2] = A[i * 2 + 1] = i > last ? 0 : q[6] * (1 - i / this.n); K.set(q[7], i * 6); K.set(q[7], i * 6 + 3);
    }
    this.g.attributes.position.needsUpdate = this.g.attributes.a.needsUpdate = this.g.attributes.col.needsUpdate = true;
  }
}

export class Gfx {
  constructor(canvas) {
    this.canvas = canvas; this.r = new THREE.WebGLRenderer({ canvas, antialias: false, powerPreference: 'high-performance', alpha: false });
    this.r.outputColorSpace = THREE.LinearSRGBColorSpace; this.r.autoClear = true;
    this.scene = new THREE.Scene(); this.cam = new THREE.PerspectiveCamera(62, 1, 0.6, 2200);
    this.sky = skyMesh(); this.scene.add(this.sky);
    this.fx = new Particles(); this.scene.add(this.fx.mesh);
    this.lines = 300; this.rt = null;
    this.post = new THREE.ShaderMaterial({
      depthTest: false, depthWrite: false,
      uniforms: { tC: { value: null }, tD: { value: null }, px: { value: new THREE.Vector2() }, uRush: { value: 0 }, uHurt: { value: 0 }, uTime: U.uTime, uRain: { value: 0 }, uWhite: { value: 0 }, uGray: { value: 0 } },
      vertexShader: 'varying vec2 u;void main(){u=uv;gl_Position=vec4(position.xy,0.,1.);}',
      fragmentShader: `varying vec2 u;uniform sampler2D tC,tD;uniform vec2 px;uniform float uRush,uHurt,uTime,uWhite,uGray,uRain;${HASH}
      float z(vec2 p){float d=texture2D(tD,p).r;return 2.*.6*2200./(2200.6-(2.*d-1.)*2199.4);}
      float by(vec2 p){vec2 a=mod(p,2.),b=mod(floor(p/2.),2.);return (a.x==a.y?(a.x*1.):(a.x>a.y?2.:3.))*.25+(b.x==b.y?(b.x*1.):(b.x>b.y?2.:3.))*.0625;}
      void main(){vec3 c=texture2D(tC,u).rgb;float d=z(u);
      float e=0.;e=max(e,z(u+vec2(px.x,0.))-d);e=max(e,z(u-vec2(px.x,0.))-d);e=max(e,z(u+vec2(0.,px.y))-d);e=max(e,z(u-vec2(0.,px.y))-d);
      float ed=step(.09*d+.55,e)*smoothstep(260.,60.,d);c=mix(c,c*vec3(.42,.36,.5),ed);
      if(uRain>.01){for(float i=0.;i<2.;i++){float x=floor((u.x+u.y*(.1+i*.05))/px.x/(1.+i));float h=h2(vec2(x,i+3.));float y=fract(u.y*(1.6-i*.5)+uTime*(2.6+h)+h*17.);c=mix(c,vec3(.8,.88,1.),step(.86,h)*step(y,.09+i*.05)*uRain*(.45-i*.12));}}
      vec2 q=u-.5;float r=length(q*vec2(1.,.8));
      if(uRush>.01){float a=floor(atan(q.y,q.x)*26.);float s=h2(vec2(a,floor(uTime*24.)));c=mix(c,vec3(1.,.97,.8),step(.8,s)*smoothstep(.3,.55,r+s*.08)*uRush*.8);}
      c=mix(c,vec3(dot(c,vec3(.3,.6,.1))),uGray);
      float g=dot(c,vec3(.3,.55,.15));c=mix(vec3(g),c,1.12);
      c*=1.-r*r*.42;c=mix(c,vec3(.9,.1,.15),uHurt*smoothstep(.1,.6,r));c=mix(c,vec3(1.),uWhite);
      float n=22.;c=floor(clamp(c,0.,1.)*n+by(floor(gl_FragCoord.xy)))/n;gl_FragColor=vec4(c,1.);}`,
    });
    this.q = new THREE.Mesh(new THREE.PlaneGeometry(2, 2), this.post); this.q.frustumCulled = false; this.qs = new THREE.Scene(); this.qs.add(this.q); this.qc = new THREE.Camera();
    this.resize();
  }
  resize() {
    const dpr = window.devicePixelRatio || 1, W = window.innerWidth || 640, H = window.innerHeight || 360, dw = Math.round(W * dpr), dh = Math.round(H * dpr);
    const s = Math.max(1, Math.round(Math.min(dw, dh * 1.4, dh) / this.lines)), w = Math.ceil(dw / s), h = Math.ceil(dh / s);
    this.r.setPixelRatio(1); this.r.setSize(w, h, false); this.canvas.style.width = w * s / dpr + 'px'; this.canvas.style.height = h * s / dpr + 'px';
    this.rt?.depthTexture?.dispose(); this.rt?.dispose();
    this.rt = new THREE.WebGLRenderTarget(w, h, { minFilter: THREE.NearestFilter, magFilter: THREE.NearestFilter, depthTexture: new THREE.DepthTexture(w, h) });
    this.post.uniforms.tC.value = this.rt.texture; this.post.uniforms.tD.value = this.rt.depthTexture; this.post.uniforms.px.value.set(1 / w, 1 / h);
    this.cam.aspect = w / h; this.cam.updateProjectionMatrix(); this.w = W; this.h = H;
  }
  render() {
    this.sky.position.copy(this.cam.position);
    this.r.setRenderTarget(this.rt); this.r.render(this.scene, this.cam);
    this.r.setRenderTarget(null); this.r.render(this.qs, this.qc);
  }
  /** Render an object to a small transparent sprite for the interface. */
  thumb(obj, size = 48, yaw = 0.6, pitch = 0.35, zoom = 1) {
    const sc = new THREE.Scene(); sc.add(obj); obj.updateMatrixWorld(true);
    const bb = new THREE.Box3().setFromObject(obj), sp = bb.getBoundingSphere(new THREE.Sphere()), R = sp.radius / zoom;
    const cam = new THREE.OrthographicCamera(-R, R, R, -R, 0.1, R * 8);
    cam.position.set(Math.sin(yaw) * Math.cos(pitch), Math.sin(pitch), Math.cos(yaw) * Math.cos(pitch)).multiplyScalar(R * 4).add(sp.center); cam.lookAt(sp.center);
    const keep = ['uSun', 'uSunC', 'uAmb', 'uGnd', 'uFogD', 'uDay'].map(k => [k, U[k].value.clone ? U[k].value.clone() : U[k].value]);
    U.uSun.value.copy(cam.position).sub(sp.center).normalize().add(new THREE.Vector3(0.3, 0.7, 0)).normalize(); U.uSunC.value.set(0.5, 0.48, 0.42); U.uAmb.value.set(0.72, 0.72, 0.78); U.uGnd.value.set(0.45, 0.42, 0.5); U.uFogD.value = 0; U.uDay.value.set(1, 1, 1);
    const rt = new THREE.WebGLRenderTarget(size, size), old = this.r.getClearAlpha(); this.r.setClearColor(0, 0); this.r.setRenderTarget(rt); this.r.clear(); this.r.render(sc, cam);
    const buf = new Uint8Array(size * size * 4); this.r.readRenderTargetPixels(rt, 0, 0, size, size, buf); this.r.setRenderTarget(null); this.r.setClearColor(0, old); rt.dispose();
    for (const [k, v] of keep) v.clone ? U[k].value.copy(v) : (U[k].value = v);
    const c = document.createElement('canvas'); c.width = c.height = size; const x = c.getContext('2d'), im = x.createImageData(size, size);
    const at = (i, j) => (i < 0 || j < 0 || i >= size || j >= size ? 0 : buf[(j * size + i) * 4 + 3]);
    for (let j = 0; j < size; j++) for (let i = 0; i < size; i++) {
      const s = (j * size + i) * 4, t = ((size - 1 - j) * size + i) * 4;
      if (buf[s + 3]) { im.data.set([buf[s], buf[s + 1], buf[s + 2], 255], t); } else if (at(i - 1, j) || at(i + 1, j) || at(i, j - 1) || at(i, j + 1)) im.data.set([43, 27, 46, 255], t);
    }
    x.putImageData(im, 0, 0); sc.remove(obj); return c.toDataURL();
  }
}
