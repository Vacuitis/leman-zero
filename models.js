// Léman Zéro : modèles 3D, assemblés à partir de formes simples. Tournés vers +x.
(function () {
'use strict';
const K = { dark: 0x24212c, steel: 0x7b8090, light: 0xc9cdd8, conc: 0x9a9288, rust: 0x8c5138, cyan: 0x66f6ff, lumen: 0xff4fd8, warn: 0xffb52e, glass: 0x2b4a68, green: 0x7dffb0, red: 0xff4030, skin: 0xd9b59a, win: 0xffd27a, tire: 0x17151c };
const H = Math.PI / 2;

// Normales lissées : les faces voisines de moins de `deg` degrés se fondent, pondérées par leur surface.
function crease(g, deg) {
  const P = g.attributes.position.array, n = P.length / 9, F = new Float32Array(n * 4), map = new Map(), cs = Math.cos(deg * Math.PI / 180), key = i => Math.round(P[i] * 2e3) + '_' + Math.round(P[i + 1] * 2e3) + '_' + Math.round(P[i + 2] * 2e3);
  for (let f = 0; f < n; f++) { const i = f * 9, ax = P[i + 3] - P[i], ay = P[i + 4] - P[i + 1], az = P[i + 5] - P[i + 2], bx = P[i + 6] - P[i], by = P[i + 7] - P[i + 1], bz = P[i + 8] - P[i + 2]; let x = ay * bz - az * by, y = az * bx - ax * bz, z = ax * by - ay * bx; const l = Math.hypot(x, y, z) || 1; F[f * 4] = x / l; F[f * 4 + 1] = y / l; F[f * 4 + 2] = z / l; F[f * 4 + 3] = l;
    for (let v = 0; v < 3; v++) { const k = key(i + v * 3); let a = map.get(k); if (!a) map.set(k, a = []); a.push(f); } }
  const N = new Float32Array(P.length);
  for (let f = 0; f < n; f++) for (let v = 0; v < 3; v++) { let x = 0, y = 0, z = 0; for (const o of map.get(key(f * 9 + v * 3))) if (F[o * 4] * F[f * 4] + F[o * 4 + 1] * F[f * 4 + 1] + F[o * 4 + 2] * F[f * 4 + 2] > cs) { const w = F[o * 4 + 3]; x += F[o * 4] * w; y += F[o * 4 + 1] * w; z += F[o * 4 + 2] * w; } const l = Math.hypot(x, y, z) || 1, j = f * 9 + v * 3; N[j] = x / l; N[j + 1] = y / l; N[j + 2] = z / l; }
  g.setAttribute('normal', new THREE.BufferAttribute(N, 3)); return g;
}
// Boîte aux arêtes adoucies (26 faces), éventuellement resserrée vers le haut.
function softBox(w, h, d, top) {
  const r = Math.min(.07, .28 * Math.min(w, h, d)), X = w / 2, Y = h / 2, Zz = d / 2, T = [], S = [-1, 1];
  const vx = (a, b, c) => [a * X, b * (Y - r), c * (Zz - r)], vy = (a, b, c) => [a * (X - r), b * Y, c * (Zz - r)], vz = (a, b, c) => [a * (X - r), b * (Y - r), c * Zz];
  const tri = (a, b, c) => { const ux = b[0] - a[0], uy = b[1] - a[1], uz = b[2] - a[2], wx = c[0] - a[0], wy = c[1] - a[1], wz = c[2] - a[2]; const nx = uy * wz - uz * wy, ny = uz * wx - ux * wz, nz = ux * wy - uy * wx; if (nx * (a[0] + b[0] + c[0]) + ny * (a[1] + b[1] + c[1]) + nz * (a[2] + b[2] + c[2]) < 0) T.push(...a, ...c, ...b); else T.push(...a, ...b, ...c); };
  const quad = (a, b, c, e) => { tri(a, b, c); tri(a, c, e); };
  for (const s of S) { quad(vx(s, -1, -1), vx(s, 1, -1), vx(s, 1, 1), vx(s, -1, 1)); quad(vy(-1, s, -1), vy(1, s, -1), vy(1, s, 1), vy(-1, s, 1)); quad(vz(-1, -1, s), vz(1, -1, s), vz(1, 1, s), vz(-1, 1, s)); }
  for (const a of S) for (const b of S) { quad(vx(a, b, -1), vx(a, b, 1), vy(a, b, 1), vy(a, b, -1)); quad(vx(a, -1, b), vx(a, 1, b), vz(a, 1, b), vz(a, -1, b)); quad(vy(-1, a, b), vy(1, a, b), vz(1, a, b), vz(-1, a, b)); for (const c of S) tri(vx(a, b, c), vy(a, b, c), vz(a, b, c)); }
  if (top !== undefined && top !== 1) for (let i = 0; i < T.length; i += 3) { const k = 1 + (top - 1) * (T[i + 1] / h + .5); T[i] *= k; T[i + 2] *= k; }
  const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(T, 3)); g.setAttribute('normal', new THREE.Float32BufferAttribute(T.slice(), 3)); return g;
}
class Mesher {
  constructor() { this.p = []; this.n = []; this.c = []; this.g = []; this.k = 0; }
  add(g, col, x, y, z, rot, glow) {
    if (this.sh) { x += this.sh[0]; y += this.sh[1]; z += this.sh[2]; } // pièces ajoutées à un corps professionnel : ramenées vers sa main
    const m = new THREE.Matrix4().compose(new THREE.Vector3(x, y, z), new THREE.Quaternion().setFromEuler(new THREE.Euler(...(rot || [0, 0, 0]))), new THREE.Vector3(1, 1, 1));
    if (g.index) g = g.toNonIndexed(); crease(g, 52); g.applyMatrix4(m);
    if (this.rig) { // pièce ajoutée à un corps animé : elle suit l'os le plus proche (main, tête ou buste) d'une image à l'autre
      const R = this.rig, bn = this.sh ? 'HandR' : y > R.A.Head[1] * R.sc[1] - .04 ? 'Head' : y > R.A.Chest[1] * R.sc[1] - .22 ? 'Chest' : null, a = bn && R.A[bn], b = bn && R.B[bn];
      if (a && b && a.length > 6 && a !== b) { const q = new THREE.Quaternion(b[3], b[4], b[5], b[6]).multiply(new THREE.Quaternion(a[3], a[4], a[5], a[6]).invert());
        g.applyMatrix4(new THREE.Matrix4().makeTranslation(b[0] * R.sc[0], b[1] * R.sc[1], b[2] * R.sc[2]).multiply(new THREE.Matrix4().makeRotationFromQuaternion(q)).multiply(new THREE.Matrix4().makeTranslation(-a[0] * R.sc[0], -a[1] * R.sc[1], -a[2] * R.sc[2]))); } }
    const P = g.attributes.position.array, Nn = g.attributes.normal.array, c = new THREE.Color(col), k = (glow || 1) * (glow ? 1 : .94 + ((this.k++ * 7) % 5) * .03); // légère variation de teinte par pièce
    for (let i = 0; i < P.length; i += 3) { this.p.push(P[i], P[i + 1], P[i + 2]); this.n.push(Nn[i], Nn[i + 1], Nn[i + 2]); this.c.push(c.r * k, c.g * k, c.b * k); this.g.push(glow > 1 ? 1 : 0); }
    return this;
  }
  box(w, h, d, col, x, y, z, rot, glow) { return w * h * d ? this.add(softBox(w, h, d), col, x, y, z, rot, glow) : this; }
  // boîte aux flancs inclinés : le dessus fait `top` fois la base
  tbox(w, h, d, top, col, x, y, z, rot, glow) { return this.add(softBox(w, h, d, top), col, x, y, z, rot, glow); }
  cyl(rt, rb, h, seg, col, x, y, z, rot, glow) { const r = Math.max(rt, rb); if (seg > 5) seg = Math.max(seg, r > .3 ? 22 : r > .09 ? 14 : 9); return this.add(new THREE.CylinderGeometry(rt, rb, h, seg), col, x, y, z, rot, glow); }
  sph(r, col, x, y, z, glow, det) { return this.add(new THREE.IcosahedronGeometry(r, r > .2 ? 3 : 2), col, x, y, z, null, glow); }
  dome(r, col, x, y, z, glow) { return this.add(new THREE.SphereGeometry(r, 10, 5, 0, Math.PI * 2, 0, H), col, x, y, z, null, glow); }
  merge(o, dx, dy, dz) { for (let i = 0; i < o.p.length; i += 3) { this.p.push(o.p[i] + (dx || 0), o.p[i + 1] + (dy || 0), o.p[i + 2] + (dz || 0)); this.n.push(o.n[i], o.n[i + 1], o.n[i + 2]); this.c.push(o.c[i], o.c[i + 1], o.c[i + 2]); this.g.push(o.g[i / 3]); } return this; }
  scale(k) { for (let i = 0; i < this.p.length; i++) this.p[i] *= k; return this; }
  // modèle professionnel précalculé (assets.js) : `paint(nom, teinte)` renvoie une couleur, ou [couleur, éclat]
  raw(name, paint, s, x, y, z, yaw) {
    const A = window.LZA && window.LZA[name]; if (!A) return this;
    if (!A.V) { const dec = (b, T) => { const t = atob(b), u = new Uint8Array(t.length); for (let i = 0; i < t.length; i++) u[i] = t.charCodeAt(i); return new T(u.buffer); }; A.V = dec(A.v, Int16Array); A.I = dec(A.i, A.V.length / 3 > 65535 ? Uint32Array : Uint16Array); }
    const q = Array.isArray(s) ? s : [s || 1, s || 1, s || 1], k = A.k, cs = Math.cos(yaw || 0), sn = Math.sin(yaw || 0), P = new Float32Array(A.I.length * 3);
    for (let i = 0; i < A.I.length; i++) { const v = A.I[i] * 3, px = A.V[v] * k * q[0], pz = A.V[v + 2] * k * q[2]; P[i * 3] = px * cs + pz * sn + (x || 0); P[i * 3 + 1] = A.V[v + 1] * k * q[1] + (y || 0); P[i * 3 + 2] = pz * cs - px * sn + (z || 0); }
    const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.BufferAttribute(P, 3)); crease(g, 40); const Nn = g.attributes.normal.array, c = new THREE.Color(); let o = 0;
    for (const [nm, hex, em, nt] of A.g) { let r = paint ? paint(nm, hex) : null, glow = em ? 2.2 : 0; if (Array.isArray(r)) { glow = r[1]; r = r[0]; } c.set(r == null ? hex : r); const m = glow || 1;
      for (let i = o * 3; i < (o + nt) * 3; i++) { this.p.push(P[i * 3], P[i * 3 + 1], P[i * 3 + 2]); this.n.push(Nn[i * 3], Nn[i * 3 + 1], Nn[i * 3 + 2]); this.c.push(c.r * m, c.g * m, c.b * m); this.g.push(glow > 1 ? 1 : 0); } o += nt; }
    return this;
  }
  build() {
    let top = .01; for (let i = 1; i < this.p.length; i += 3) top = Math.max(top, this.p[i]);
    const c = this.c.slice(), lim = Math.min(top, 1.1); // les parties basses sont assombries, comme une ombre de contact
    for (let i = 0; i < this.g.length; i++) if (!this.g[i]) { const f = .58 + .42 * Math.min(1, Math.max(0, this.p[i * 3 + 1]) / (lim * .6)); c[i * 3] *= f; c[i * 3 + 1] *= f; c[i * 3 + 2] *= f; }
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.Float32BufferAttribute(this.p, 3)); g.setAttribute('normal', new THREE.Float32BufferAttribute(this.n, 3)); g.setAttribute('color', new THREE.Float32BufferAttribute(c, 3));
    return g;
  }
}
// rangée de fenêtres éclairées le long de x (ou de z si side)
const wins = (m, n, x0, x1, y, z, side, col) => { for (let i = 0; i < n; i++) { const t = n === 1 ? .5 : i / (n - 1), p = x0 + (x1 - x0) * t; if ((i * 5 + n) % 4 === 3) continue; side ? m.box(.03, .12, .14, col || K.win, z, y, p, null, 2.4) : m.box(.14, .12, .03, col || K.win, p, y, z, null, 2.4); } return m; };

// Silhouette d'un combattant selon sa faction : crête, masque aux yeux bleus, tatouages de métal, costume.
function manOld(fac, tc) {
  const m = new Mesher();
  if (fac === 'priest') return m.cyl(.1, .21, .46, 7, 0x2c3350, 0, .23, 0).cyl(.215, .215, .03, 7, tc, 0, .03, 0, null, 1.6).box(.05, .4, .1, tc, .13, .26, 0, null, 1.5).box(.16, .1, .32, 0x2c3350, 0, .44, 0).box(.07, .2, .07, 0x2c3350, .04, .36, .17).box(.07, .2, .07, 0x2c3350, .04, .36, -.17)
    .sph(.115, 0x2c3350, -.01, .6, 0, 1, 1).box(.05, .15, .14, K.light, .09, .6, 0).box(.03, .03, .035, K.cyan, .115, .625, .04, null, 3.2).box(.03, .03, .035, K.cyan, .115, .625, -.04, null, 3.2);
  m.box(.11, .2, .08, K.dark, 0, .12, .06).box(.11, .2, .08, K.dark, 0, .12, -.06).box(.15, .05, .09, K.tire, .02, .025, .06).box(.15, .05, .09, K.tire, .02, .025, -.06);
  if (fac === 'crazy') m.box(.17, .26, .27, K.skin, 0, .36, 0).box(.06, .24, .29, K.dark, -.07, .37, 0).box(.18, .04, .28, K.dark, 0, .25, 0).box(.2, .07, .1, K.light, 0, .5, .16).box(.2, .07, .1, K.light, 0, .5, -.16).cyl(0, .03, .08, 4, K.light, 0, .57, .17).cyl(0, .03, .08, 4, K.light, 0, .57, -.17)
    .box(.08, .2, .07, K.skin, .03, .36, .18).box(.08, .2, .07, K.skin, .03, .36, -.18).sph(.09, K.skin, 0, .6, 0, 1, 1).box(.24, .13, .035, tc, -.01, .72, 0, null, 2.2);
  else if (fac === 'tough') m.box(.22, .3, .38, K.skin, 0, .38, 0).box(.1, .26, .1, K.skin, 0, .36, .25).box(.1, .26, .1, K.skin, 0, .36, -.25).box(.23, .035, .39, K.light, 0, .44, 0, null, 1.4).box(.23, .035, .39, K.light, 0, .32, 0, null, 1.4).box(.11, .035, .11, K.light, 0, .4, .25, null, 1.4).box(.11, .035, .11, K.light, 0, .4, -.25, null, 1.4)
    .box(.24, .07, .4, tc, 0, .24, 0, null, 1.5).sph(.095, K.skin, 0, .64, 0, 1, 1).box(.1, .03, .1, K.light, 0, .72, 0, null, 1.4).box(.04, .05, .12, K.dark, .08, .6, 0);
  else m.box(.17, .26, .27, 0x17151e, 0, .36, 0).box(.02, .2, .08, K.light, .09, .38, 0).box(.02, .14, .03, tc, .1, .36, 0, null, 1.6).box(.08, .22, .07, K.skin, 0, .36, .17).box(.08, .22, .07, K.skin, 0, .36, -.17).box(.085, .05, .075, tc, 0, .4, .17, null, 2).box(.085, .05, .075, tc, 0, .4, -.17, null, 2).box(.085, .04, .075, tc, 0, .3, .17, null, 2).box(.085, .04, .075, tc, 0, .3, -.17, null, 2)
    .sph(.09, K.skin, 0, .6, 0, 1, 1).box(.14, .05, .15, 0x0e0c12, -.02, .68, 0).box(.03, .03, .16, 0x0e0c12, .08, .61, 0);
  return m;
}
const wheel = (m, x, z, r, w) => m.cyl(r, r, w, 12, K.tire, x, r, z, [H, 0, 0]).cyl(r * .55, r * .55, w + .02, 8, K.light, x, r, z, [H, 0, 0]);
const hull = tc => { // châssis commun des blindés : flancs inclinés, chenilles, galets, phares
  const m = new Mesher().tbox(1.08, .26, .6, .82, K.steel, 0, .36, 0).box(1.0, .1, .56, K.dark, 0, .2, 0).tbox(.34, .2, .58, .7, K.steel, .46, .36, 0, [0, 0, -.35]).box(.36, .08, .5, K.dark, -.36, .5, 0).cyl(.035, .035, .3, 6, K.rust, -.56, .46, .16, [0, 0, H]).cyl(.035, .035, .3, 6, K.rust, -.56, .46, -.16, [0, 0, H]);
  for (const z of [-.38, .38]) { m.box(1.16, .2, .18, K.tire, 0, .15, z).box(1.2, .05, .2, K.dark, 0, .28, z).box(.5, .03, .03, tc, -.1, .4, z * .8, null, 1.7); for (let i = 0; i < 5; i++) m.cyl(.085, .085, .2, 8, K.steel, -.46 + i * .23, .12, z, [H, 0, 0]); }
  return m.box(.03, .05, .08, K.win, .57, .38, .2, null, 3).box(.03, .05, .08, K.win, .57, .38, -.2, null, 3);
};
const bike = (tc, flame) => { // moto : roues à jantes, carénage, fourche, pilote couché
  const m = new Mesher(); wheel(m, .33, 0, .18, .11); wheel(m, -.33, 0, .18, .11);
  m.cyl(.2, .2, .03, 12, tc, .33, .18, 0, [H, 0, 0], 2.2).cyl(.2, .2, .03, 12, tc, -.33, .18, 0, [H, 0, 0], 2.2)
    .tbox(.6, .14, .17, .7, flame ? K.dark : tc, 0, .33, 0, [0, 0, .1], flame ? 1 : 1.25).box(.3, .05, .18, tc, .04, .42, 0, [0, 0, .1], 1.6).cyl(0, .11, .3, 6, flame ? K.steel : K.light, .37, .38, 0, [0, 0, -H - .25]).box(.03, .2, .03, K.steel, .34, .3, .07, [0, 0, .4]).box(.03, .2, .03, K.steel, .34, .3, -.07, [0, 0, .4])
    .box(.3, .08, .13, K.dark, -.24, .4, 0, [0, 0, .22]).cyl(.03, .04, .34, 6, K.rust, -.3, .26, .09, [0, 0, H + .15]).box(.04, .04, .06, K.win, .5, .4, 0, null, 3.2).box(.05, .04, .12, K.red, -.44, .42, 0, null, 3)
    .box(.16, .26, .22, flame ? K.skin : K.dark, -.05, .54, 0, [0, 0, -.55]).box(.22, .06, .06, flame ? K.skin : K.dark, .14, .5, .12, [0, 0, -.3]).box(.22, .06, .06, flame ? K.skin : K.dark, .14, .5, -.12, [0, 0, -.3]).sph(.085, flame ? K.skin : K.light, .1, .67, 0, 1, 1);
  if (flame) m.box(.05, .2, .24, K.dark, -.13, .52, 0, [0, 0, -.5]).box(.22, .12, .035, tc, .09, .78, 0, null, 2.4).cyl(.035, .045, .4, 6, K.steel, .44, .36, .12, [0, 0, -H]).cyl(.035, .045, .4, 6, K.steel, .44, .36, -.12, [0, 0, -H]).cyl(0, .05, .14, 6, K.warn, .72, .36, .12, [0, 0, -H], 3).cyl(0, .05, .14, 6, K.warn, .72, .36, -.12, [0, 0, -H], 3).cyl(.06, .06, .2, 8, K.rust, -.2, .3, -.12, [0, 0, H]).cyl(.05, 0, .2, 6, K.warn, -.57, .3, 0, [0, 0, -H], 3);
  else m.box(.04, .03, .16, K.dark, .1, .7, 0);
  return m;
};

const MODEL = {
  drone: tc => { const m = new Mesher().tbox(.82, .26, .58, .8, K.steel, 0, .4, 0).box(.84, .06, .6, K.dark, 0, .28, 0).box(.5, .04, .05, K.warn, 0, .5, .25, null, 1.6).box(.5, .04, .05, K.warn, 0, .5, -.25, null, 1.6).box(.16, .3, .68, K.dark, .47, .3, 0, [0, 0, -.2]).box(.3, .12, .3, tc, .12, .58, 0, null, 1.4).box(.03, .08, .2, K.glass, .28, .58, 0, null, 1.6)
      .sph(.18, K.lumen, -.26, .62, 0, 2.2, 1).cyl(.2, .2, .05, 10, K.dark, -.26, .52, 0).box(.03, .05, .08, K.win, .43, .46, .2, null, 3).box(.03, .05, .08, K.win, .43, .46, -.2, null, 3);
    for (let i = -2; i <= 2; i++) m.cyl(0, .035, .1, 4, K.light, .56, .2, i * .14, [0, 0, -H]);
    for (const x of [.26, -.26]) for (const z of [.24, -.24]) m.cyl(.12, .12, .06, 10, K.dark, x, .22, z).cyl(.09, .09, .07, 10, K.cyan, x, .2, z, null, 2.2);
    return m; },
  percerail: (tc, lv, fac) => man(fac, tc).box(.66, .07, .07, K.light, .22, .44, .14).box(.2, .1, .09, K.dark, .02, .43, .14).box(.12, .09, .09, K.cyan, .56, .44, .14, null, 2.5).box(.05, .12, .04, K.dark, .34, .37, .14),
  chaineur: tc => { const m = man('crazy', tc); for (let i = 0; i < 7; i++) m.box(.08, .05, .05, K.cyan, .2 + i * .09, .42 - i * i * .01, .18, [0, 0, -i * .12], 2.6); return m.box(.05, .05, .05, K.steel, .14, .4, .18); },
  dynamo: tc => { const m = man('crazy', tc).box(.14, .28, .26, K.steel, -.17, .42, 0).box(.15, .04, .27, K.warn, -.17, .42, 0, null, 1.6).cyl(.045, .045, .22, 8, K.cyan, -.17, .66, .08, null, 2.8).cyl(.045, .045, .22, 8, K.cyan, -.17, .66, -.08, null, 2.8); for (let i = 0; i < 9; i++) m.box(.08, .06, .06, K.cyan, .2 + i * .09, .5 - Math.sin(i * .9) * .1, .18, null, 2.8); return m.scale(1.15); },
  acolyte: tc => man('priest', tc).cyl(.018, .018, .8, 5, K.light, .1, .4, .2).sph(.07, K.cyan, .1, .84, .2, 3, 1).add(new THREE.TorusGeometry(.09, .012, 4, 10), K.light, .1, .84, .2, [0, H, 0]),
  pirate: tc => man('priest', tc).cyl(.02, .02, .9, 5, K.light, .1, .45, .22).sph(.08, tc, .1, .94, .22, 2.6, 1).add(new THREE.TorusGeometry(.17, .022, 5, 14), K.cyan, -.01, .82, 0, [H, 0, 0], 3).box(.3, .05, .36, tc, -.02, .47, 0, null, 1.5).box(.03, .3, .22, tc, -.13, .28, 0, null, 1.3).scale(1.22),
  cogneur: tc => man('tough', tc).cyl(.06, .03, .54, 8, K.light, .2, .62, .25, [0, 0, -.9]).cyl(.065, .065, .05, 8, K.steel, .34, .73, .25, [0, 0, -.9]).scale(1.2),
  colosse: tc => man('tough', tc).tbox(.28, .1, .18, .7, K.steel, 0, .57, .27).tbox(.28, .1, .18, .7, K.steel, 0, .57, -.27).cyl(.03, .03, .7, 6, K.dark, .25, .6, .25, [0, 0, -1]).box(.22, .2, .3, K.steel, .52, .78, .25, [0, 0, -1]).box(.23, .06, .31, tc, .52, .78, .25, [0, 0, -1], 1.6).box(.12, .12, .2, K.rust, -.14, .42, 0).scale(1.75),
  kobun: tc => man('yakuza', tc).box(.16, .05, .05, K.dark, .2, .4, .17).box(.16, .05, .05, K.dark, .2, .4, -.17).box(.04, .08, .04, K.dark, .14, .36, .17).box(.04, .08, .04, K.dark, .14, .36, -.17),
  lame: tc => man('yakuza', tc).box(.66, .02, .045, K.light, .4, .5, .17, [0, 0, .35], 1.9).box(.1, .03, .06, K.dark, .08, .39, .17, [0, 0, .35]).box(.2, .035, .2, tc, 0, .655, 0, null, 2).box(.3, .03, .04, K.dark, -.1, .5, -.1, [0, 0, .9]).scale(1.08),
  flammeuse: tc => bike(tc, 1),
  moto: tc => bike(tc, 0),
  char: tc => hull(tc).cyl(.012, .012, .5, 4, K.light, -.4, .75, .22),
  char_t: tc => new Mesher().tbox(.56, .22, .5, .72, K.light, -.04, .62, 0).box(.2, .16, .3, K.steel, .24, .6, 0).box(.3, .03, .3, tc, -.1, .74, 0, null, 1.6).cyl(.09, .09, .05, 8, K.dark, -.12, .76, .1).cyl(.055, .06, .7, 8, K.dark, .62, .6, 0, [0, 0, H]).cyl(.08, .08, .14, 8, K.dark, .93, .6, 0, [0, 0, H]).box(.22, .04, .04, K.dark, .1, .76, -.16).box(.16, .12, .08, K.steel, -.34, .62, 0),
  frelon: tc => { const m = new Mesher().add(new THREE.OctahedronGeometry(.3, 1).scale(1.35, .5, .75), K.steel, 0, 0, 0).box(.5, .05, .08, K.dark, -.42, .02, 0).box(.04, .2, .3, tc, -.64, .08, 0, null, 1.5).box(.28, .06, .2, tc, -.08, .15, 0, null, 1.5).sph(.09, K.cyan, .32, -.02, 0, 2.4, 1).box(.34, .07, .07, K.dark, .1, -.14, .2).box(.34, .07, .07, K.dark, .1, -.14, -.2).box(.04, .05, .05, K.red, .28, -.14, .2, null, 3).box(.04, .05, .05, K.red, .28, -.14, -.2, null, 3);
    for (const [a, b] of [[1, 1], [1, -1], [-1, 1], [-1, -1]]) m.box(.44, .04, .05, K.dark, a * .26, .05, b * .26, [0, -a * b * .78, 0]).cyl(.05, .05, .1, 6, K.steel, a * .42, .08, b * .42).cyl(.21, .21, .015, 14, K.light, a * .42, .14, b * .42, null, 1.5);
    return m; },
  mortier: tc => { const m = new Mesher().tbox(.92, .22, .58, .85, K.steel, 0, .32, 0).box(.3, .2, .46, K.steel, .32, .5, 0).box(.03, .1, .36, K.glass, .47, .52, 0, null, 1.6).box(.4, .05, .5, tc, -.24, .45, 0, null, 1.4).cyl(.13, .16, .85, 10, K.dark, -.12, .68, 0, [0, 0, -.7]).cyl(.165, .165, .06, 10, K.steel, -.28, .5, 0, [0, 0, -.7]).cyl(.145, .145, .06, 10, K.warn, .17, 1.02, 0, [0, 0, -.7], 2.6).box(.3, .04, .06, K.dark, -.5, .2, .3, [0, .4, 0]).box(.3, .04, .06, K.dark, -.5, .2, -.3, [0, -.4, 0]).box(.03, .05, .08, K.win, .47, .36, .2, null, 3).box(.03, .05, .08, K.win, .47, .36, -.2, null, 3);
    for (const x of [-.32, 0, .32]) for (const z of [-.31, .31]) wheel(m, x, z, .13, .1); return m; },
  tourelle: tc => { const m = new Mesher().cyl(.42, .47, .12, 8, K.conc, 0, .06, 0).cyl(.3, .4, .26, 8, K.dark, 0, .25, 0).cyl(.34, .34, .05, 8, tc, 0, .37, 0, null, 1.8); for (let i = 0; i < 8; i++) m.box(.13, .1, .09, K.conc, Math.cos(i * .785) * .43, .16, Math.sin(i * .785) * .43, [0, -i * .785, 0]); return m; },
  tourelle_t: tc => new Mesher().tbox(.46, .24, .42, .75, K.steel, 0, .57, 0).box(.2, .04, .3, tc, -.08, .7, 0, null, 1.5).cyl(.04, .04, .52, 6, K.dark, .42, .58, .1, [0, 0, H]).cyl(.04, .04, .52, 6, K.dark, .42, .58, -.1, [0, 0, H]).box(.06, .07, .3, K.red, .69, .58, 0, null, 3).sph(.06, K.cyan, -.1, .74, .12, 2.4).box(.14, .14, .2, K.dark, -.26, .56, 0),
  reacteur: tc => { const m = new Mesher().tbox(1.84, .16, 1.84, .95, K.dark, 0, .08, 0);
    for (const [x, z] of [[-.42, -.4], [.42, .4]]) m.cyl(.3, .46, .95, 14, K.conc, x, .64, z).cyl(.34, .34, .06, 14, K.steel, x, 1.12, z).cyl(.26, .26, .04, 14, K.cyan, x, 1.16, z, null, 2.6).cyl(.4, .43, .07, 14, tc, x, .45, z, null, 1.5).cyl(.47, .47, .05, 14, K.rust, x, .2, z);
    m.box(.62, .44, .62, K.steel, .45, .38, -.45).tbox(.66, .1, .66, .8, tc, .45, .65, -.45, null, 1.4).box(.58, .3, .5, K.steel, -.45, .31, .5).box(.6, .04, .1, K.warn, -.45, .44, .74, null, 1.6).cyl(.05, .05, .7, 8, K.rust, 0, .3, 0, [0, .78, H]).cyl(.04, .04, .5, 8, K.rust, .45, .3, 0, [H, 0, 0]);
    return wins(wins(m, 3, .25, .65, .42, -.13, 0), 2, -.6, -.3, .36, .76, 0); },
  raffinerie: tc => { const m = new Mesher().tbox(2.84, .14, 2.84, .97, K.dark, 0, .07, 0);
    for (const x of [-.78, .42]) { m.cyl(.5, .5, 1.2, 14, K.conc, x, .74, -.72).dome(.5, K.light, x, 1.34, -.72).cyl(.52, .52, .12, 14, K.lumen, x, .95, -.72, null, 2.2).cyl(.53, .53, .05, 14, K.rust, x, .3, -.72).box(.05, 1.2, .08, K.dark, x + .5, .74, -.56); }
    m.cyl(.05, .05, 1.2, 8, K.rust, -.18, 1.2, -.72, [0, 0, H]).box(1.3, .66, 1, K.steel, -.62, .47, .7).tbox(1.36, .2, 1.06, .7, tc, -.62, .9, .7, null, 1.35).box(.4, .42, .05, K.dark, -.62, .35, 1.21).cyl(.06, .06, .9, 8, K.rust, -.62, .9, .2, [H, 0, 0])
      .cyl(.62, .62, .04, 16, K.steel, .72, .16, .66).cyl(.4, .4, .05, 16, K.dark, .72, .17, .66).cyl(.09, .11, .7, 8, K.dark, 1.22, .5, -.2).cyl(.08, .08, .04, 8, K.warn, 1.22, .86, -.2, null, 3);
    for (let i = 0; i < 10; i++) m.box(.07, .04, .07, K.warn, .72 + Math.cos(i * .628) * .52, .2, .66 + Math.sin(i * .628) * .52, null, 2.6);
    return wins(wins(m, 4, -1.1, -.15, .55, 1.21, 0), 3, .4, 1, .5, .04, 1); },
  caserne: tc => { const m = new Mesher().tbox(1.8, .1, 1.7, .97, K.dark, 0, .05, 0).box(1.6, .74, 1.36, K.conc, 0, .47, -.04).tbox(1.68, .2, 1.44, .72, K.steel, 0, .94, -.04).box(.5, .52, .06, K.dark, -.2, .36, .66).box(.62, .05, .3, tc, -.2, .66, .8, [.25, 0, 0], 1.5)
      .box(.09, .46, .06, K.green, .5, .58, .68, null, 2.8).box(.32, .12, .06, K.green, .5, .58, .69, null, 2.8).box(.34, .2, .3, K.steel, -.45, 1.12, -.3).box(.3, .04, .26, K.dark, -.45, 1.23, -.3).cyl(.015, .015, .7, 4, K.light, .5, 1.3, -.4).sph(.04, K.red, .5, 1.66, -.4, 3)
      .add(new THREE.CylinderGeometry(.34, .34, .9, 10, 1, false, 0, Math.PI), tc, .74, .1, .1, [H, 0, H], 1.25).box(.05, .7, .05, tc, -.8, .6, .68, null, 1.6);
    return wins(wins(m, 4, -.5, .45, .6, -.81, 1), 5, -.6, .6, .6, -.73, 0); },
  usine: tc => { const m = new Mesher().tbox(2.8, .1, 2.2, .98, K.dark, 0, .05, 0).box(2.6, .86, 1.96, K.steel, 0, .53, -.02).box(1.14, .7, .06, K.dark, 0, .45, .98).box(1.22, .07, .1, K.warn, 0, .83, .99, null, 2).box(.07, .74, .1, K.warn, -.6, .46, .99, null, 1.4).box(.07, .74, .1, K.warn, .6, .46, .99, null, 1.4);
    for (let i = 0; i < 4; i++) m.box(1.1, .03, .02, K.steel, 0, .2 + i * .16, 1.02);
    for (const x of [-.87, 0, .87]) m.box(.88, .32, 1.98, K.conc, x, 1.03, -.02, [0, 0, .32]).box(.04, .22, 1.7, K.win, x + .4, 1.06, -.02, [0, 0, .32], 2);
    for (const [x, h] of [[-1.05, 1.1], [-.7, .9]]) m.cyl(.13, .17, h, 8, K.dark, x, 1 + h / 2, -.72).cyl(.18, .18, .06, 8, K.rust, x, 1 + h * .6, -.72).cyl(.11, .11, .05, 8, K.warn, x, 1.02 + h, -.72, null, 3);
    m.cyl(.24, .24, .9, 10, K.rust, 1.05, .34, -.6, [H, 0, 0]).box(.06, .8, .5, tc, -1.33, .55, .6, null, 1.5).box(.06, .8, .5, tc, 1.33, .55, .6, null, 1.5);
    return wins(m, 6, -1.1, 1.1, .6, -1.01, 0); },
  labo: tc => { const m = new Mesher().tbox(1.84, .2, 1.84, .95, K.dark, 0, .1, 0).cyl(.72, .78, .16, 12, K.steel, -.2, .28, .1).add(new THREE.IcosahedronGeometry(.62, 1), K.glass, -.2, .4, .1, null, 1.5).sph(.3, K.cyan, -.2, .52, .1, 2.2, 1).box(.6, .4, .5, K.conc, .55, .4, .6).tbox(.64, .08, .54, .85, tc, .55, .64, .6, null, 1.5)
      .cyl(.03, .03, .9, 5, K.light, .6, .75, -.55).add(new THREE.SphereGeometry(.36, 10, 4, 0, Math.PI * 2, 0, 1.1), K.light, .6, 1.02, -.55, [2.2, 0, .5]).sph(.05, K.red, .52, 1.2, -.42, 3);
    for (let i = 0; i < 6; i++) { const a = i * 1.047; m.box(.07, .5, .07, K.light, -.2 + Math.cos(a) * .76, .45, .1 + Math.sin(a) * .76).sph(.05, tc, -.2 + Math.cos(a) * .76, .74, .1 + Math.sin(a) * .76, 2.4); }
    return wins(m, 3, .35, .75, .42, .86, 0); },
  noyau: (tc, lv) => { const m = new Mesher().cyl(1.4, 1.48, .16, 8, K.dark, 0, .08, 0).cyl(1.18, 1.32, .3, 8, K.conc, 0, .31, 0).cyl(.58, .8, 1.15, 8, K.steel, 0, 1.03, 0).cyl(.84, .84, .09, 8, tc, 0, .68, 0, null, 2).cyl(.92, .92, .06, 12, K.rust, 0, .5, 0).cyl(.68, .62, .12, 8, K.dark, 0, 1.66, 0).add(new THREE.SphereGeometry(.4, 10, 5, 0, Math.PI * 2, 0, H), K.glass, 0, 1.7, 0, null, 1.6);
    for (let i = 0; i < 8; i++) { const a = i * .785 + .39; m.box(.05, .13, .16, K.win, Math.cos(a) * .7, .98, Math.sin(a) * .7, [0, -a, 0], 2.4).box(.05, .1, .12, K.win, Math.cos(a) * .64, 1.3, Math.sin(a) * .64, [0, -a, 0], 2.4); }
    for (let i = 0; i < 4; i++) { const a = i * H + .78, x = Math.cos(a), z = Math.sin(a); m.tbox(.5, .72, .36, .7, K.steel, x * 1.02, .62, z * 1.02, [0, -a, 0]).box(.4, .07, .3, tc, x * 1.02, 1.0, z * 1.02, [0, -a, 0], 1.5).box(.04, .5, .16, tc, x * 1.28, .6, z * 1.28, [0, -a, 0], 1.4); }
    m.cyl(.025, .025, .8, 4, K.light, .1, 2.3, 0).sph(.06, K.red, .1, 2.72, 0, 3).add(new THREE.SphereGeometry(.2, 8, 4, 0, Math.PI * 2, 0, 1.1), K.light, -.3, 1.86, .2, [2.4, 0, .4]);
    if (lv >= 2) { m.cyl(.7, .7, .08, 8, tc, 0, 1.42, 0, null, 2.2); for (let i = 0; i < 4; i++) { const a = i * H; m.tbox(.2, 1.2, .2, .6, K.light, Math.cos(a) * 1.22, .9, Math.sin(a) * 1.22); m.sph(.09, K.cyan, Math.cos(a) * 1.22, 1.58, Math.sin(a) * 1.22, 2.6, 1); } }
    if (lv >= 3) { m.add(new THREE.TorusGeometry(.95, .06, 6, 20), K.lumen, 0, 2.2, 0, [H, 0, 0], 2.4).add(new THREE.OctahedronGeometry(.28), K.lumen, 0, 2.35, 0, null, 2.6).cyl(1.36, 1.36, .05, 8, K.lumen, 0, .47, 0, null, 1.8); }
    return m; },
  bateau: () => { const m = new Mesher().add(new THREE.CylinderGeometry(.8, .5, 4.4, 8, 1).scale(1, 1, .55), K.rust, 0, .45, 0, [0, 0, H]).box(3.4, .08, .8, 0x5b3a30, 0, .86, 0).box(1, .6, .7, 0xa39a8c, -.9, 1.2, 0).tbox(1.06, .12, .76, .85, K.rust, -.9, 1.56, 0).cyl(.1, .13, .8, 8, K.dark, -.3, 1.3, 0).box(.5, .3, .5, 0x6b5a50, .9, 1.02, 0).cyl(.02, .02, 1.3, 4, 0x5b3a30, 1.4, 1.5, 0);
    for (let i = 0; i < 4; i++) m.box(.14, .14, .03, 0x1b1a22, -1.2 + i * .2, 1.25, .36); return m; },
};
const HEIGHT = { noyau: 2.4, usine: 1.9, raffinerie: 1.6, reacteur: 1.3, caserne: 1.3, labo: 1.3, tourelle: .8 };
// Corps professionnels des combattants, avec les signes de chaque faction : crête, masque aux yeux bleus, tatouages de métal, costume.
// image de marche demandée par l'affichage : '' (debout), 'a' ou 'b' (une jambe en avant, puis l'autre)
const posed = n => { const p = window.LZM && window.LZM.pose; return p && window.LZA[n + '_' + p] ? n + '_' + p : n; };
// décalage des armes : elles suivent la main droite d'une image à l'autre (repos, course, frappe)
const rigOf = (n, sc) => { const A = window.LZA, a = A[n].at, b = A[posed(n)].at; return a && b && a.Head && b.Head ? { A: a, B: b, sc } : null; };
const grip = (n, sc, base) => { if (rigOf(n, sc)) return base; const A = window.LZA, a0 = A[n].at && A[n].at.HandR, p = A[posed(n)], a1 = p.at && p.at.HandR; return a0 && a1 ? [base[0] + (a1[0] - a0[0]) * sc[0], base[1] + (a1[1] - a0[1]) * sc[1], base[2] + (a1[2] - a0[2]) * sc[2]] : base; };
function man(fac, tc) {
  if (!window.LZA || window.LZA.off || !window.LZA['m_' + fac]) return manOld(fac, tc);
  const m = new Mesher(), robe = 0x2c3350; m.rig = rigOf('m_' + fac, fac === 'tough' ? [1.8, .98, 1.8] : fac === 'crazy' ? [1.5, 1, 1.5] : [1.5, .95, 1.5]);
  // corps élargis exprès : à l'échelle d'un jeu de stratégie, des proportions réalistes seraient illisibles
  if (fac === 'crazy') m.raw(posed('m_crazy'), n => /^Red/.test(n) ? [tc, 1.6] : n === 'Black' ? 0x3a3446 : null, [1.5, 1, 1.5]).cyl(0, .05, .14, 5, K.light, -.02, .8, .25).cyl(0, .05, .14, 5, K.light, -.02, .8, -.25).box(.1, .04, .54, K.dark, -.02, .725, 0)
    .cyl(0, .05, .2, 4, tc, .07, 1, 0, [0, 0, -.35], 2).cyl(0, .055, .24, 4, tc, -.01, 1.03, 0, null, 2).cyl(0, .055, .22, 4, tc, -.09, 1.01, 0, [0, 0, .4], 2).cyl(0, .05, .18, 4, tc, -.16, .95, 0, [0, 0, .8], 2);
  else if (fac === 'tough') m.raw(posed('m_tough'), n => n === 'Red_Dark' ? tc : n === 'Hair' ? K.dark : null, [1.8, .98, 1.8]).box(.22, .03, .5, 0x9aa0b4, .07, .67, 0).box(.21, .03, .46, 0x9aa0b4, .07, .58, 0).box(.13, .035, .13, 0x9aa0b4, .05, .67, .36).box(.13, .035, .13, 0x9aa0b4, .05, .67, -.36);
  else if (fac === 'priest') m.raw(posed('m_priest'), n => n === 'Visor' ? [K.cyan, 3] : n === 'Swat' ? 0x5868a8 : n === 'Skin' ? K.light : 0x3a4470, [1.5, .95, 1.5]).cyl(.19, .31, .46, 9, 0x3a4470, 0, .23, 0).cyl(.32, .32, .035, 9, tc, 0, .03, 0, null, 1.6).box(.04, .4, .12, tc, .23, .27, 0, null, 1.5)
    .box(.03, .16, .17, K.light, .045, .875, 0).box(.02, .035, .05, K.cyan, .065, .895, .045, null, 3.2).box(.02, .035, .05, K.cyan, .065, .895, -.045, null, 3.2);
  else m.raw(posed('m_yakuza'), n => n === 'Tie' ? [tc, 2.2] : n === 'Hair' ? 0x0e0c12 : n === 'Suit' ? 0x2c3444 : null, [1.5, .95, 1.5]).box(.03, .035, .19, 0x0e0c12, .09, .885, 0).box(.09, .045, .1, tc, .2, .7, .245, null, 2).box(.09, .045, .1, tc, .18, .6, -.23, null, 2).box(.02, .2, .05, tc, .1, .62, 0, null, 2);
  m.sh = grip('m_' + fac, fac === 'tough' ? [1.8, .98, 1.8] : fac === 'crazy' ? [1.5, 1, 1.5] : [1.5, .95, 1.5], [.08, .29, .07]); return m;
}
// L'Explorateur : commando unique de chaque faction, plus grand et plus détaillé que la troupe.
function hero(fac, tc) {
  const m = new Mesher(), S = [1.6, 1.08, 1.6];
  if (!window.LZA || window.LZA.off || !window.LZA['x_' + fac]) { const o = manOld(fac, tc); o.box(.5, .06, .06, K.light, .3, .44, .17).box(.1, .08, .08, tc, .5, .44, .17, null, 2.4).box(.14, .24, .24, K.steel, -.16, .42, 0).cyl(.012, .012, .4, 4, K.light, -.18, .7, .08).sph(.04, tc, -.18, .9, .08, 3).cyl(.34, .34, .02, 14, tc, 0, .012, 0, null, 1.8); return o.scale(1.25); }
  m.rig = rigOf('x_' + fac, fac === 'tough' ? [1.85, 1.1, 1.85] : S);
  if (fac === 'crazy') m.raw(posed('x_crazy'), n => /^Red/.test(n) ? [tc, 1.8] : n === 'Black' ? 0x3a3446 : n === 'LightBlue' ? 0x4a5a72 : null, S)
    .cyl(0, .06, .26, 4, tc, .09, 1.1, 0, [0, 0, -.35], 2.2).cyl(0, .065, .3, 4, tc, 0, 1.14, 0, null, 2.2).cyl(0, .065, .28, 4, tc, -.1, 1.11, 0, [0, 0, .4], 2.2).cyl(0, .06, .22, 4, tc, -.18, 1.04, 0, [0, 0, .8], 2.2)
    .cyl(0, .055, .16, 5, K.light, -.02, .88, .27).cyl(0, .055, .16, 5, K.light, -.02, .88, -.27).box(.03, .04, .2, K.cyan, .1, .955, 0, null, 2.6);
  else if (fac === 'priest') m.raw(posed('x_priest'), n => n === 'SciFi_Light_Accent' ? tc : n === 'SciFi_Light' ? K.light : n === 'SciFi_Main' ? 0x4a5a94 : n === 'SciFi_MainDark' ? 0x2c3350 : null, S)
    .box(.02, .04, .06, K.cyan, .13, 1.0, .05, null, 3.4).box(.02, .04, .06, K.cyan, .13, 1.0, -.05, null, 3.4).add(new THREE.TorusGeometry(.2, .018, 5, 18), K.cyan, 0, 1.2, 0, [H, 0, 0], 3);
  else if (fac === 'tough') m.raw(posed('x_tough'), n => n === 'Green' ? new THREE.Color(tc).multiplyScalar(.6).getHex() : n === 'LightGreen' ? tc : n === 'Hair' ? K.dark : null, [1.85, 1.1, 1.85])
    .box(.24, .03, .52, 0x9aa0b4, .04, .78, 0).box(.14, .04, .14, 0x9aa0b4, .03, .78, .38).box(.14, .04, .14, 0x9aa0b4, .03, .78, -.38).cyl(.07, .035, .6, 8, K.light, -.2, .75, -.1, [.5, 0, 0]);
  else m.raw(posed('x_yakuza'), n => n === 'Suit' ? 0xe6e0d6 : n === 'Tie' ? [tc, 2.4] : n === 'Hair' ? 0x0e0c12 : n === 'White' ? 0x1a1820 : null, S)
    .box(.03, .04, .2, 0x0e0c12, .1, .995, 0).box(.02, .22, .06, tc, .11, .7, 0, null, 2.2).box(.7, .025, .05, K.light, -.16, .72, 0, [.9, 0, .9], 1.9).box(.14, .04, .07, K.dark, -.16, .5, .14, [.9, 0, .9]);
  // équipement d'exploration commun : fusil, sac à antenne, balise et halo au sol
  m.sh = grip('x_' + fac, fac === 'tough' ? [1.85, 1.1, 1.85] : S, [0, 0, 0]); m.box(.52, .06, .06, K.light, .44, .8, .25).box(.16, .11, .08, K.dark, .26, .78, .25).box(.1, .08, .08, tc, .68, .8, .25, null, 2.6).box(.05, .12, .04, K.dark, .34, .72, .25); m.sh = null;
  return m.box(.13, .26, .26, K.steel, -.17, .72, 0).box(.14, .05, .27, tc, -.17, .76, 0, null, 1.8).cyl(.012, .012, .46, 4, K.light, -.2, 1.05, .09).sph(.045, tc, -.2, 1.3, .09, 3.2)
    .cyl(.36, .36, .02, 16, tc, 0, .012, 0, null, 1.8).cyl(.3, .3, .024, 16, K.dark, 0, .012, 0);
}
MODEL.explo = (tc, lv, fac) => hero(fac, tc);
// Modèles professionnels (assets.js, packs Quaternius en CC0) quand ils sont chargés ; sinon les formes maison ci-dessus restent en place.
if (window.LZA) {
  const dim = (c, k) => new THREE.Color(c).multiplyScalar(k).getHex();
  const team = (tc, re, extra) => (nm, hex) => extra && extra[nm] !== undefined ? extra[nm] : nm === 'Main_Dark' && re.test('Main') ? dim(tc, .55) : re.test(nm) || re.test(hex) ? tc : /^(Eye|Material)$/.test(nm) ? [K.red, 2.6] : null;
  // couleurs d'origine des modèles ; la faction n'apparaît qu'en touches (bandes, tourelle, voyants)
  // moto (Kenney, CC0) et son pilote assis, aux couleurs de la faction
  const RP = { crazy: n => /^Red/.test(n) ? [0, 1.6] : n === 'Black' ? 0x3a3446 : null, tough: n => n === 'Red_Dark' ? [0, 1] : n === 'Hair' ? K.dark : null, priest: n => n === 'Visor' ? [K.cyan, 3] : n === 'Swat' ? 0x5868a8 : n === 'Skin' ? K.light : 0x3a4470, yakuza: n => n === 'Tie' ? [0, 2.2] : n === 'Hair' ? 0x0e0c12 : n === 'Suit' ? 0x2c3444 : null };
  const ride = (tc, fac, flame) => { fac = RP[fac] ? fac : flame ? 'crazy' : 'yakuza';
    const m = new Mesher().raw('bike', (nm, hex) => { const c = new THREE.Color(hex); return c.g > c.r * 1.4 ? [tc, 1.25] : c.r > c.g * 1.6 ? [K.red, 3] : null; }, BK[0])
      .raw('r_' + fac, n => { const r = RP[fac](n); return Array.isArray(r) && r[0] === 0 ? [tc, r[1]] : r; }, BK[1], BK[2], BK[3], 0)
      .box(.03, .07, .09, K.win, .56, .47, 0, null, 3.2);
    if (flame) m.cyl(.03, .04, .3, 6, K.steel, .34, .5, .13, [0, 0, -H]).cyl(.03, .04, .3, 6, K.steel, .34, .5, -.13, [0, 0, -H]).cyl(0, .045, .14, 6, K.warn, .56, .5, .13, [0, 0, -H], 3).cyl(0, .045, .14, 6, K.warn, .56, .5, -.13, [0, 0, -H], 3).cyl(.05, 0, .2, 6, K.warn, -.72, .2, .12, [0, 0, -H], 3);
    return m; };
  const BK = [1.25, [1.3, 1.05, 1.3], -.2, .05];
  const FRY = {};
  const pro = { char: tc => new Mesher().raw('tank3', team(tc, /^Main_Light$/), .9).box(.5, .012, .1, tc, -.05, .365, .28, null, 1.8).box(.5, .012, .1, tc, -.05, .365, -.28, null, 1.8), char_t: tc => new Mesher().raw('tank3_t', team(tc, /^Main$/), .9),
    percerail: tc => new Mesher().raw(posed('walker'), team(tc, /^Main$/), .78),
    mortier: tc => new Mesher().raw('tank4', team(tc, /^Main_Light$/), .88).box(.36, .012, .3, tc, -.2, .4, 0, null, 1.8),
    tourelle: tc => new Mesher().raw('tdouble', team(tc, /^Orange$/, { Orange: [tc, 1.8] }), .96), tourelle_t: tc => new Mesher().raw('tdouble_t', null, .96).box(.2, .03, .26, tc, -.08, .5, 0, null, 1.6),
    frelon0: tc => new Mesher().raw('flyer', team(tc, /^(Main|Material\.001)$/), .78, 0, -.2, 0),
    // Frelon : un vaisseau léger différent par faction (pack de vaisseaux Quaternius)
    frelon: (tc, lv, fac) => window.LZA['fr_' + fac] ? new Mesher().raw('fr_' + fac, (nm, hex) => { const c = new THREE.Color(hex), l = (c.r + c.g + c.b) / 3; return c.r > c.b * 1.6 ? [tc, 1.35] : l > .2 ? 0x8f95b8 : l > .05 ? 0x4a4f72 : 0x1c1a2a; }, FRY[fac] ? .95 : .95, 0, .0, 0, FRY[fac] || 0).box(.04, .04, .1, K.cyan, -.46 * (FRY[fac] ? -1 : 1), .1, 0, null, 3) : pro.frelon0(tc),
    drone: tc => new Mesher().raw('rover2', team(tc, /#646464/), .84),
    // Lame fantôme : cyber-assassin au sabre (kit cyberpunk Quaternius), avec ses propres animations
    lame: tc => new Mesher().raw(posed('ninja'), n => n === 'Main' ? 0x4a5474 : n === 'Black' ? 0x1c1a26 : n === 'Accent' ? [tc, 1.7] : n === 'Accent_Dark' ? dim(tc, .6) : /^Blade/.test(n) ? [0xeaf6ff, 2.6] : n === 'Material' ? [tc, 3] : null, 1.12),
    // Hiérophante : grand automate des Priests (pack de robots Quaternius), avec ses propres animations
    pirate: tc => { const m = new Mesher().raw(posed('stan'), (nm, hex) => { const c = new THREE.Color(hex), l = (c.r + c.g + c.b) / 3; return c.g > c.r * 1.25 ? dim(tc, .6) : c.r > c.b * 1.6 ? 0x232a44 : l > .25 ? 0x7f8fd0 : l > .08 ? 0x4a5a94 : 0x1c2238; }, 1.32);
      return /^d/.test(window.LZM.pose || '') ? m : m.add(new THREE.TorusGeometry(.2, .022, 5, 16), K.cyan, 0, 1.46, 0, [H, 0, 0], 3).sph(.05, K.cyan, .13, 1.2, 0, 3.2); }, moto: (tc, lv, fac) => ride(tc, fac, 0), flammeuse: (tc, lv, fac) => ride(tc, fac, 1) };
  // bâtiments : modules de base spatiale arrondis, habillés aux couleurs de la faction
  const skin = (tc, glass) => (nm, hex) => hex === '#acacac' ? 0x77719c : hex === '#747474' ? (glass ? [glass, 1.5] : 0x2c2940) : hex === '#646464' ? [tc, 1.7] : hex === '#f4f4f4' ? [0x2f6fe0, 1.3] : hex === '#343434' ? [K.win, 2.2] : null;
  // Noyau propre à chaque faction : garage (Crazy), temple à flèches (Priests), salle en briques (Tough), tour en bois à étages (Yakuzas)
  const HQ = {
    crazy: { s: [1.05, .72, 1.05], top: 2.05, c: { Main: 0x4f4a6c, Dark: 0x2e2b42, Bricks: 0x5b5578, White: [0xffe08a, 2], DarkBrown: 0x221f30 }, x: (m, tc) => m.box(1.5, .06, .06, K.warn, 0, .75, 1.1, null, 2.4).box(.06, .7, .06, K.warn, -.75, .4, 1.1, null, 2.4).box(.06, .7, .06, K.warn, .75, .4, 1.1, null, 2.4).box(.06, .06, 2.0, tc, 1.08, 1.0, 0, null, 2.4).box(.06, .06, 2.0, tc, -1.08, 1.0, 0, null, 2.4).box(2.0, .06, .06, tc, 0, 1.0, -1.08, null, 2.4).cyl(.09, .09, .9, 8, 0x221f30, .9, 2.3, -.7).sph(.12, K.fire, .9, 2.8, -.7, 2.6) },
    priest: { s: [1.3, .8, 1.3], top: 2.5, k: 1.5, c: { Walls: 0x6f6c96, Stone: 0x454160 }, x: (m, tc) => m.add(new THREE.TorusGeometry(1.0, .03, 6, 32), K.cyan, 0, 1.5, 0, [H, 0, 0], 2.6).sph(.1, K.cyan, .62, 1.75, .62, 2.6).sph(.1, K.cyan, -.62, 1.75, .62, 2.6).sph(.1, K.cyan, .62, 1.75, -.62, 2.6).sph(.1, K.cyan, -.62, 1.75, -.62, 2.6) },
    tough: { s: [1.08, .74, 1.08], top: 1.98, c: { Main: 0x5a4c62, Bricks: 0x5e5068, Dark: 0x262433, White: [0xffe08a, 1.9], DarkWood: 0x3a3350, Light: 0x77708c, Black: 0x15131f }, x: (m, tc) => m.box(2.1, .08, .08, tc, 0, .98, 1.12, null, 2.4).box(.08, .08, 2.1, tc, 1.12, .98, 0, null, 2.4).box(.08, .08, 2.1, tc, -1.12, .98, 0, null, 2.4).box(2.1, .08, .08, tc, 0, .98, -1.12, null, 2.4).box(.9, .3, .05, K.warn, 0, 1.5, 1.12, null, 2.2) },
    yakuza: { s: [1.25, .82, 1.25], top: 2.55, k: 2, c: { Wood: 0x6a3a52, Wood_Light: [0xff3d6e, 1.6] }, x: (m, tc) => m.box(.05, .5, .3, [0xff3d6e][0], 1.12, .7, .5, null, 2.4).box(.05, .5, .3, K.cyan, 1.12, .7, -.5, null, 2.4).sph(.1, 0xff3d6e, 1.0, 1.5, 1.0, 2.6).sph(.1, 0xff3d6e, -1.0, 1.5, 1.0, 2.6) } };
  const pad = (r, n) => new Mesher().cyl(r, r + .06, .1, n || 20, 0x4b4456, 0, .05, 0);
  // caserne et usine propres à chaque faction, dans la même famille de formes que son Noyau
  const FBC = { Green: 0x2a4a6a, RoofBricks: 0x2e2b42, Stone: 0x454160, Stone_Light: 0x6f6c96, Walls: 0x6f6c96, Wood: 0x4a3552, Wood_Light: 0x7a5a86, Gold: [0xffe08a, 1.6], Metal_Light: 0x77708c, Windows: [0xffc870, 1.25], Glass: [0x46e0f0, 1.8], White: [0xffe08a, 1.8], Black: 0x15131f, DarkWood: 0x3a3350, DarkBrown: 0x221f30, Light: 0x77708c };
  const FB = { bk: { crazy: [1.05, 0], tough: [1.05, 0], priest: [1, 0], yakuza: [1, 0] }, us: { crazy: [1.05, H], tough: [1.0, H], priest: [.95, 0], yakuza: [1.0, H] }, lb: { crazy: [1, 0], tough: [1, 0], priest: [.9, 0], yakuza: [.72, 0] } };
  const fb = (kind, old, size) => (tc, lv, fac) => { const q = HQ[fac], f = FB[kind][fac]; if (!q || !f || !window.LZA[kind + '_' + fac]) return old(tc, lv, fac);
    const m = new Mesher().tbox(size, .1, size, .93, 0x4b4456, 0, .05, 0).raw(kind + '_' + fac, nm => q.c[nm] !== undefined ? q.c[nm] : nm === 'Main' ? [tc, q.k || 1.7] : FBC[nm] !== undefined ? FBC[nm] : null, f[0], 0, .08, 0, f[1]);
    if (kind === 'bk' && fac === 'crazy') m.box(1.5, .05, .07, tc, 0, 1.87, 0, null, 2.4).box(1.5, .05, .07, K.warn, 0, 1.62, .52, null, 2.2).box(1.5, .05, .07, K.warn, 0, 1.62, -.52, null, 2.2);
    if (kind === 'bk' && fac === 'tough') m.box(1.62, .06, .06, tc, 0, 1.4, .8, null, 2.4).box(1.62, .06, .06, tc, 0, 1.4, -.8, null, 2.4).box(.06, .06, 1.62, tc, .8, 1.4, 0, null, 2.4).box(.06, .06, 1.62, tc, -.8, 1.4, 0, null, 2.4).box(.5, .22, .05, K.warn, 0, 1.55, .8, null, 2.2);
    if (kind === 'us' && (fac === 'crazy' || fac === 'tough')) m.box(2.5, .07, .07, tc, 0, fac === 'crazy' ? 1.2 : 1.98, 0, null, 2.4);
    const e = size / 2 - .06; return m.box(size - .1, .05, .06, tc, 0, .13, e, null, 2.2).box(size - .1, .05, .06, tc, 0, .13, -e, null, 2.2).box(.06, .05, size - .1, tc, e, .13, 0, null, 2.2).box(.06, .05, size - .1, tc, -e, .13, 0, null, 2.2); };
  Object.assign(pro, {
    noyau: (tc, lv, fac) => { const q = HQ[fac]; if (!q || !window.LZA['hq_' + fac]) return pro.noyau0(tc, lv);
      const m = pad(1.44).raw('hq_' + fac, (nm, hex) => q.c[nm] !== undefined ? q.c[nm] : nm === 'Main' ? [tc, q.k || 1.7] : q.c[nm] !== undefined ? q.c[nm] : null, q.s, 0, .08, 0, q.yaw || 0).add(new THREE.TorusGeometry(1.36, .04, 6, 40), tc, 0, .14, 0, [H, 0, 0], 2.2);
      q.x(m, tc); m.sph(.14 + lv * .04, K.lumen, 0, q.top + .25, 0, 1.7);
      if (lv >= 2) m.raw('b_radar', skin(tc), .55, 1.05, .08, .95, .6).cyl(.42, .42, .04, 16, tc, 0, q.top, 0, null, 2.4);
      if (lv >= 3) m.add(new THREE.TorusGeometry(.6, .035, 6, 28), K.lumen, 0, q.top + .3, 0, [H, 0, 0], 2.8).raw('b_ant', skin(tc), .36, -1.05, .08, .95);
      return m; },
    noyau0: (tc, lv) => { const m = pad(1.44).raw('b_base', skin(tc), 2.72, 0, .08, 0).cyl(1.39, 1.39, .05, 24, tc, 0, .13, 0, null, 2).sph(.5, K.lumen, 0, 1.42, 0, 1.7);
      if (lv >= 2) m.raw('b_radar', skin(tc), .62, .95, .82, -.75, .6).raw('b_solar', skin(tc), .8, -1.0, .78, .78, 2.4).cyl(.5, .5, .05, 16, tc, 0, 1.66, 0, null, 2.4);
      if (lv >= 3) m.raw('b_ant', skin(tc), .42, 0, 1.6, 0).sph(.16, K.lumen, 0, 2.66, 0, 3).add(new THREE.TorusGeometry(.72, .035, 6, 28), K.lumen, 0, 1.95, 0, [H, 0, 0], 2.8);
      return m; },
    reacteur: tc => pad(.95).raw('b_dome', skin(tc, 0x46e0f0), 1.72, 0, .08, 0).sph(.46, K.cyan, 0, .42, 0, 2.2).cyl(.9, .9, .045, 20, tc, 0, .12, 0, null, 1.8),
    raffinerie: tc => new Mesher().tbox(2.84, .1, 2.84, .93, 0x4b4456, 0, .05, 0).raw('b_cyl', skin(tc), 1.3, -.68, .08, -.62).raw('b_cyl', skin(tc), 1.3, .7, .08, -.62).raw('b_conn', skin(tc), .9, 0, .3, -.62, H).raw('b_long', skin(tc), 2.3, 0, .08, .78)
      .cyl(.3, .3, .05, 12, K.lumen, -.68, 1.1, -.62, null, 2.6).cyl(.3, .3, .05, 12, K.lumen, .7, 1.1, -.62, null, 2.6).box(.5, .3, .5, K.lumen, 1.05, .25, .1, [0, .5, 0], 2.2).box(.3, .2, .3, K.lumen, .82, .2, .32, [0, .2, .3], 2.2),
    caserne: tc => new Mesher().tbox(1.84, .1, 1.84, .93, 0x4b4456, 0, .05, 0).raw('b_sup', skin(tc), 1.5, 0, .08, 0).raw('b_single', skin(tc), 1.5, 0, .3, 0).box(.1, .42, .14, K.green, .78, 1.0, 0, null, 2.6).box(.1, .14, .42, K.green, .78, 1.0, 0, null, 2.6).box(.1, .04, 1.1, tc, 0, 1.79, 0, null, 2),
    usine: tc => new Mesher().tbox(2.84, .1, 2.84, .93, 0x4b4456, 0, .05, 0).raw('b_L', skin(tc), 2.7, 0, .08, 0).raw('b_vent', skin(tc), .5, -.7, 1.3, -.7).raw('b_vent', skin(tc), .5, -.1, 1.3, -.7).box(.06, .5, .9, K.warn, 1.36, .5, .7, null, 2).box(2.2, .05, .12, K.warn, 0, .16, 1.38, null, 1.8),
    labo: tc => new Mesher().tbox(1.84, .1, 1.84, .93, 0x4b4456, 0, .05, 0).raw('b_long', skin(tc), 1.75, 0, .08, .35).raw('b_radar', skin(tc), .7, -.35, .08, -.5, 2.2).sph(.2, K.cyan, .5, .5, -.55, 2.6).cyl(.03, .03, .5, 6, K.light, .5, .25, -.55).box(1.2, .05, .1, tc, 0, 1.02, .35, null, 1.8) });
  pro.caserne = fb('bk', pro.caserne, 1.84); { const lab = fb('lb', pro.labo, 1.84); pro.labo = (tc, lv, fac) => { const m = lab(tc, lv, fac); return window.LZA['lb_' + fac] ? m.raw('b_radar', skin(tc), .5, .62, .08, -.62, 2.2).sph(.16, K.cyan, -.62, .34, .62, 2.6).cyl(.03, .03, .34, 6, K.light, -.62, .17, .62) : m; }; } pro.usine = fb('us', pro.usine, 2.84);
  for (const k in pro) { const old = MODEL[k]; MODEL[k] = (tc, lv, fac) => window.LZA.off ? old(tc, lv, fac) : pro[k](tc, lv, fac); }
}
window.LZM = { crease, Mesher, MODEL, HEIGHT, K, H };
})();
