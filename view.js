// Léman Zéro : affichage 3D (three.js) et effets dessinés par-dessus en 2D.
(function () {
'use strict';
const Z = window.Sim, T = Z.T;
const TEAM = { crazy: 0x8fe000, priest: 0x2f8bff, tough: 0xff8a1f, yakuza: 0xf0243e };
const CSS = { crazy: '#a6f02a', priest: '#4b9dff', tough: '#ff9a3d', yakuza: '#ff4d63' };
const K = { dark: 0x262433, steel: 0x777d92, light: 0xc3c9d9, cyan: 0x66f6ff, lumen: 0xff4fd8, warn: 0xffb52e, glass: 0x24405e, rust: 0x8a4a35, green: 0x7dffb0, red: 0xff4030, skin: 0xd9b59a };
const PITCH = 0.96, FOV = 32;

/* ---------- assemblage de formes simples en un seul maillage ---------- */
class Mesher {
  constructor() { this.p = []; this.n = []; this.c = []; }
  add(g, col, x, y, z, rot, glow) {
    const m = new THREE.Matrix4().compose(new THREE.Vector3(x, y, z), new THREE.Quaternion().setFromEuler(new THREE.Euler(...(rot || [0, 0, 0]))), new THREE.Vector3(1, 1, 1));
    if (g.index) g = g.toNonIndexed(); g.applyMatrix4(m);
    const P = g.attributes.position.array, Nn = g.attributes.normal.array, c = new THREE.Color(col), k = glow || 1;
    for (let i = 0; i < P.length; i += 3) { this.p.push(P[i], P[i + 1], P[i + 2]); this.n.push(Nn[i], Nn[i + 1], Nn[i + 2]); this.c.push(c.r * k, c.g * k, c.b * k); }
    return this;
  }
  box(w, h, d, col, x, y, z, rot, glow) { return this.add(new THREE.BoxGeometry(w, h, d), col, x, y, z, rot, glow); }
  cyl(rt, rb, h, seg, col, x, y, z, rot, glow) { return this.add(new THREE.CylinderGeometry(rt, rb, h, seg), col, x, y, z, rot, glow); }
  sph(r, col, x, y, z, glow, det) { return this.add(new THREE.IcosahedronGeometry(r, det || 0), col, x, y, z, null, glow); }
  scale(k) { for (let i = 0; i < this.p.length; i++) this.p[i] *= k; return this; }
  build() {
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.Float32BufferAttribute(this.p, 3)); g.setAttribute('normal', new THREE.Float32BufferAttribute(this.n, 3)); g.setAttribute('color', new THREE.Float32BufferAttribute(this.c, 3));
    return g;
  }
}
const H = Math.PI / 2;
// Silhouette d'un combattant selon sa faction : crête, masque aux yeux bleus, tatouages de métal, costume.
function man(fac, tc) {
  const m = new Mesher();
  if (fac === 'priest') return m.cyl(.1, .2, .46, 6, 0x2c3350, 0, .23, 0).box(.05, .4, .1, tc, .13, .26, 0, null, 1.5).box(.16, .1, .3, 0x2c3350, 0, .44, 0).sph(.115, 0x2c3350, -.01, .6, 0).box(.05, .15, .14, K.light, .09, .6, 0).box(.03, .03, .035, K.cyan, .115, .625, .04, null, 3.2).box(.03, .03, .035, K.cyan, .115, .625, -.04, null, 3.2);
  m.box(.14, .22, .2, K.dark, 0, .11, 0);
  if (fac === 'crazy') m.box(.17, .26, .27, K.skin, 0, .36, 0).box(.06, .24, .29, K.dark, -.07, .37, 0).box(.2, .07, .1, K.light, 0, .5, .16).box(.2, .07, .1, K.light, 0, .5, -.16).sph(.09, K.skin, 0, .6, 0).box(.24, .13, .035, tc, -.01, .72, 0, null, 2.2);
  else if (fac === 'tough') m.box(.22, .3, .38, K.skin, 0, .38, 0).box(.1, .26, .1, K.skin, 0, .36, .25).box(.1, .26, .1, K.skin, 0, .36, -.25).box(.23, .035, .39, K.light, 0, .44, 0, null, 1.4).box(.23, .035, .39, K.light, 0, .32, 0, null, 1.4).box(.11, .035, .11, K.light, 0, .4, .25, null, 1.4).box(.11, .035, .11, K.light, 0, .4, -.25, null, 1.4).box(.24, .07, .4, tc, 0, .24, 0, null, 1.5).sph(.095, K.skin, 0, .64, 0).box(.1, .03, .1, K.light, 0, .72, 0, null, 1.4);
  else m.box(.17, .26, .27, 0x17151e, 0, .36, 0).box(.02, .2, .08, K.light, .09, .38, 0).box(.08, .22, .07, K.skin, 0, .36, .17).box(.08, .22, .07, K.skin, 0, .36, -.17).box(.085, .05, .075, tc, 0, .4, .17, null, 2).box(.085, .05, .075, tc, 0, .4, -.17, null, 2).box(.085, .04, .075, tc, 0, .3, .17, null, 2).box(.085, .04, .075, tc, 0, .3, -.17, null, 2).sph(.09, K.skin, 0, .6, 0).box(.14, .05, .15, 0x0e0c12, -.02, .68, 0).box(.03, .03, .16, 0x0e0c12, .08, .61, 0);
  return m;
}
// Modèles, tournés vers +x. tc = couleur du camp.
const MODEL = {
  drone: tc => new Mesher().box(.8, .26, .56, K.steel, 0, .38, 0).box(.82, .06, .2, K.warn, 0, .38, 0).box(.16, .34, .66, K.dark, .46, .34, 0).box(.34, .1, .34, tc, -.05, .56, 0, null, 1.4).sph(.17, K.lumen, -.3, .6, 0, 2.2)
    .cyl(.1, .1, .08, 6, K.cyan, .25, .2, .22, null, 2).cyl(.1, .1, .08, 6, K.cyan, .25, .2, -.22, null, 2).cyl(.1, .1, .08, 6, K.cyan, -.25, .2, .22, null, 2).cyl(.1, .1, .08, 6, K.cyan, -.25, .2, -.22, null, 2),
  percerail: (tc, lv, fac) => man(fac, tc).box(.66, .07, .07, K.light, .22, .44, .14).box(.12, .09, .09, K.cyan, .56, .44, .14, null, 2.5),
  chaineur: tc => { const m = man('crazy', tc); for (let i = 0; i < 6; i++) m.box(.09, .05, .05, K.cyan, .2 + i * .1, .42 - i * i * .012, .17, [0, 0, -i * .12], 2.6); return m; },
  dynamo: tc => { const m = man('crazy', tc).box(.14, .26, .26, K.steel, -.17, .42, 0).cyl(.045, .045, .2, 6, K.cyan, -.17, .64, .08, null, 2.8).cyl(.045, .045, .2, 6, K.cyan, -.17, .64, -.08, null, 2.8); for (let i = 0; i < 8; i++) m.box(.09, .06, .06, K.cyan, .2 + i * .1, .5 - Math.sin(i * .9) * .1, .17, null, 2.8); return m.scale(1.15); },
  acolyte: tc => man('priest', tc).cyl(.018, .018, .8, 4, K.light, .1, .4, .2).sph(.07, K.cyan, .1, .84, .2, 3),
  pirate: tc => man('priest', tc).cyl(.02, .02, .9, 4, K.light, .1, .45, .22).sph(.08, tc, .1, .94, .22, 2.6).add(new THREE.TorusGeometry(.17, .022, 4, 12), K.cyan, -.01, .82, 0, [H, 0, 0], 3).box(.3, .05, .34, tc, -.02, .47, 0, null, 1.5).scale(1.22),
  cogneur: tc => man('tough', tc).cyl(.055, .03, .52, 6, K.light, .2, .62, .25, [0, 0, -.9]).scale(1.2),
  colosse: tc => man('tough', tc).box(.26, .09, .16, K.steel, 0, .56, .27).box(.26, .09, .16, K.steel, 0, .56, -.27).cyl(.03, .03, .7, 5, K.dark, .25, .6, .25, [0, 0, -1]).box(.22, .2, .3, K.steel, .52, .78, .25, [0, 0, -1]).box(.23, .06, .31, tc, .52, .78, .25, [0, 0, -1], 1.6).scale(1.75),
  kobun: tc => man('yakuza', tc).box(.16, .05, .05, K.dark, .2, .4, .17).box(.16, .05, .05, K.dark, .2, .4, -.17),
  lame: tc => man('yakuza', tc).box(.66, .02, .045, K.light, .38, .5, .17, [0, 0, .35], 1.9).box(.2, .035, .2, tc, 0, .655, 0, null, 2).scale(1.08),
  flammeuse: tc => new Mesher().cyl(.18, .18, .12, 10, K.dark, .32, .18, 0, [H, 0, 0]).cyl(.18, .18, .12, 10, K.dark, -.32, .18, 0, [H, 0, 0]).cyl(.1, .1, .14, 6, K.light, .32, .18, 0, [H, 0, 0]).cyl(.1, .1, .14, 6, K.light, -.32, .18, 0, [H, 0, 0])
    .box(.66, .13, .15, K.dark, 0, .31, 0, [0, 0, .1]).box(.3, .06, .16, tc, .05, .4, 0, [0, 0, .1], 1.6).cyl(.035, .045, .4, 5, K.steel, .42, .36, .1, [0, 0, -H]).cyl(.035, .045, .4, 5, K.steel, .42, .36, -.1, [0, 0, -H]).cyl(0, .05, .14, 5, K.warn, .7, .36, .1, [0, 0, -H], 3).cyl(0, .05, .14, 5, K.warn, .7, .36, -.1, [0, 0, -H], 3)
    .cyl(.05, 0, .2, 5, K.warn, -.55, .3, 0, [0, 0, -H], 3).box(.12, .2, .12, K.dark, -.3, .44, 0).box(.16, .24, .22, K.skin, -.06, .52, 0, [0, 0, -.5]).box(.05, .2, .24, K.dark, -.14, .5, 0, [0, 0, -.5]).sph(.085, K.skin, .08, .66, 0).box(.22, .12, .035, tc, .07, .77, 0, null, 2.4),
  moto: tc => new Mesher().cyl(.17, .17, .1, 10, K.dark, .3, .17, 0, [H, 0, 0]).cyl(.17, .17, .1, 10, K.dark, -.3, .17, 0, [H, 0, 0])
    .cyl(.19, .19, .04, 10, tc, .3, .17, 0, [H, 0, 0], 2.4).cyl(.19, .19, .04, 10, tc, -.3, .17, 0, [H, 0, 0], 2.4)
    .box(.62, .12, .13, tc, 0, .3, 0, [0, 0, .12], 1.2).cyl(0, .1, .3, 5, K.light, .36, .36, 0, [0, 0, -H - .3]).box(.3, .1, .12, K.dark, -.22, .38, 0, [0, 0, .25])
    .box(.16, .26, .2, K.dark, -.04, .5, 0, [0, 0, -.6]).sph(.08, K.light, .1, .62, 0).box(.06, .05, .12, K.red, -.42, .36, 0, null, 3),
  char: tc => new Mesher().box(1.05, .3, .64, K.steel, 0, .3, 0).box(1.15, .26, .2, K.dark, 0, .15, .4).box(1.15, .26, .2, K.dark, 0, .15, -.4).box(.3, .05, .64, tc, -.3, .47, 0, null, 1.4).box(.2, .14, .5, K.dark, .5, .34, 0, [0, 0, -.5]),
  char_t: tc => new Mesher().box(.5, .22, .46, K.light, -.05, .58, 0).box(.3, .04, .3, tc, -.08, .7, 0, null, 1.5).cyl(.055, .055, .66, 6, K.dark, .5, .58, 0, [0, 0, H]).cyl(.075, .075, .12, 6, K.dark, .82, .58, 0, [0, 0, H]),
  frelon: tc => { const m = new Mesher().add(new THREE.OctahedronGeometry(.3).scale(1.3, .55, .8), K.steel, 0, 0, 0).box(.28, .06, .2, tc, -.1, .15, 0, null, 1.5).box(.12, .1, .1, K.cyan, .3, 0, 0, null, 2.4).box(.3, .07, .07, K.dark, .1, -.14, .2).box(.3, .07, .07, K.dark, .1, -.14, -.2); for (const [a, b] of [[1, 1], [1, -1], [-1, 1], [-1, -1]]) m.box(.42, .04, .05, K.dark, a * .26, .05, b * .26, [0, -a * b * .78, 0]).cyl(.2, .2, .02, 10, K.light, a * .42, .1, b * .42, null, 1.6); return m; },
  mortier: tc => { const m = new Mesher().box(.9, .24, .56, K.steel, 0, .3, 0).box(.4, .06, .56, tc, -.25, .44, 0, null, 1.4).cyl(.13, .15, .8, 8, K.dark, .1, .62, 0, [0, 0, -.7]).cyl(.14, .14, .06, 8, K.warn, .37, .93, 0, [0, 0, -.7], 2.6); for (const x of [-.32, 0, .32]) for (const z of [-.31, .31]) m.cyl(.13, .13, .1, 8, K.dark, x, .13, z, [H, 0, 0]); return m; },
  tourelle: tc => new Mesher().cyl(.34, .44, .34, 8, K.dark, 0, .17, 0).cyl(.36, .36, .06, 8, tc, 0, .36, 0, null, 1.8),
  tourelle_t: tc => new Mesher().box(.42, .24, .4, K.steel, 0, .56, 0).box(.2, .05, .4, tc, -.08, .7, 0, null, 1.5).cyl(.04, .04, .5, 5, K.dark, .4, .58, .1, [0, 0, H]).cyl(.04, .04, .5, 5, K.dark, .4, .58, -.1, [0, 0, H]).box(.06, .07, .3, K.red, .66, .58, 0, null, 3),
  reacteur: tc => new Mesher().box(1.8, .2, 1.8, K.dark, 0, .1, 0).cyl(.36, .46, 1, 10, K.light, -.4, .7, -.38).cyl(.36, .46, 1, 10, K.light, .4, .7, .38).cyl(.3, .3, .05, 10, K.cyan, -.4, 1.21, -.38, null, 2.6).cyl(.3, .3, .05, 10, K.cyan, .4, 1.21, .38, null, 2.6).box(.6, .4, .6, K.steel, .45, .4, -.45).box(.62, .08, .62, tc, .45, .62, -.45, null, 1.5).box(.6, .3, .5, K.steel, -.45, .35, .5),
  raffinerie: tc => new Mesher().box(2.8, .14, 2.8, K.dark, 0, .07, 0).cyl(.52, .52, 1.3, 10, K.light, -.75, .79, -.7).cyl(.52, .52, 1.3, 10, K.light, .45, .79, -.7).cyl(.54, .54, .12, 10, K.lumen, -.75, 1.0, -.7, null, 2.2).cyl(.54, .54, .12, 10, K.lumen, .45, 1.0, -.7, null, 2.2)
    .box(1.3, .7, 1, K.steel, -.6, .49, .7).box(1.34, .1, 1.04, tc, -.6, .88, .7, null, 1.5).cyl(.6, .6, .04, 12, K.steel, .7, .16, .65).cyl(.5, .5, .05, 12, K.warn, .7, .17, .65, null, 1.6).cyl(.4, .4, .06, 12, K.dark, .7, .18, .65).box(.14, .5, .14, K.dark, 1.2, .4, -.7).box(1, .1, .1, K.steel, -.15, .5, -.7),
  caserne: tc => new Mesher().box(1.7, .8, 1.5, K.steel, 0, .4, 0).box(1.76, .1, 1.56, tc, 0, .85, 0, null, 1.5).box(.5, .5, .06, K.dark, 0, .25, .76).box(.12, .5, .08, K.green, .55, .5, .77, null, 2.8).box(.36, .14, .08, K.green, .55, .5, .78, null, 2.8).box(.5, .26, .5, K.light, -.4, 1.03, -.3).cyl(.02, .02, .6, 4, K.light, .5, 1.2, -.4).sph(.05, K.red, .5, 1.5, -.4, 3),
  usine: tc => { const m = new Mesher().box(2.7, .9, 2.1, K.steel, 0, .45, 0).box(1.1, .66, .06, K.dark, 0, .33, 1.06).box(1.1, .06, .08, K.warn, 0, .7, 1.07, null, 2).cyl(.14, .18, 1, 6, K.dark, -1, 1.2, -.7).cyl(.14, .18, 1, 6, K.dark, -.6, 1.1, -.7).cyl(.12, .12, .05, 6, K.warn, -1, 1.72, -.7, null, 3).cyl(.12, .12, .05, 6, K.warn, -.6, 1.62, -.7, null, 3); for (const x of [-.9, 0, .9]) m.box(.92, .3, 2.14, x === 0 ? K.light : tc, x, 1.0, 0, [0, 0, .3], x === 0 ? 1 : 1.5); return m; },
  labo: tc => new Mesher().box(1.8, .3, 1.8, K.dark, 0, .15, 0).sph(.62, K.glass, -.2, .45, .1, 1, 1).sph(.3, K.cyan, -.2, .5, .1, 2.2, 1).box(1.84, .08, .3, tc, 0, .32, .76, null, 1.5).cyl(.03, .03, .9, 4, K.light, .6, .75, -.55).add(new THREE.SphereGeometry(.34, 8, 4, 0, Math.PI * 2, 0, 1.1), K.light, .6, 1.0, -.55, [2.2, 0, .5]),
  noyau: (tc, lv) => { const m = new Mesher().cyl(1.3, 1.45, .36, 8, K.steel, 0, .18, 0).cyl(.62, .8, 1.3, 8, K.dark, 0, 1.0, 0).cyl(.84, .84, .1, 8, tc, 0, .75, 0, null, 2).cyl(.5, .62, .3, 8, K.light, 0, 1.8, 0); for (let i = 0; i < 4; i++) { const a = i * H + .78; m.box(.5, .7, .34, K.steel, Math.cos(a) * 1.02, .6, Math.sin(a) * 1.02, [0, -a, 0]); m.box(.52, .08, .36, tc, Math.cos(a) * 1.02, .98, Math.sin(a) * 1.02, [0, -a, 0], 1.5); }
    m.cyl(.03, .03, .7, 4, K.light, 0, 2.3, 0).sph(.07, K.red, 0, 2.68, 0, 3);
    if (lv >= 2) { m.cyl(.7, .7, .09, 8, tc, 0, 1.4, 0, null, 2.2); for (let i = 0; i < 4; i++) { const a = i * H; m.box(.16, 1.2, .16, K.light, Math.cos(a) * 1.2, .9, Math.sin(a) * 1.2); m.sph(.09, K.cyan, Math.cos(a) * 1.2, 1.56, Math.sin(a) * 1.2, 2.6); } }
    if (lv >= 3) { m.add(new THREE.TorusGeometry(.95, .06, 5, 16), K.lumen, 0, 2.15, 0, [H, 0, 0], 2.4).add(new THREE.OctahedronGeometry(.3), K.lumen, 0, 2.15, 0, null, 2.6).cyl(1.36, 1.36, .06, 8, K.lumen, 0, .38, 0, null, 1.8); }
    return m; },
  bateau: () => new Mesher().add(new THREE.CylinderGeometry(.8, .5, 4.4, 6, 1).scale(1, 1, .55), K.rust, 0, .45, 0, [0, 0, H]).box(3.4, .08, .8, 0x5b3a30, 0, .86, 0).box(1, .6, .7, 0xa39a8c, -.9, 1.2, 0).box(1.04, .08, .74, K.rust, -.9, 1.52, 0).cyl(.1, .13, .8, 6, K.dark, -.3, 1.3, 0).box(.5, .3, .5, 0x6b5a50, .9, 1.02, 0),
};
const HEIGHT = { noyau: 2.4, usine: 1.7, raffinerie: 1.5, reacteur: 1.3, caserne: 1.2, labo: 1.3, tourelle: .8 };

/* ---------- scène ---------- */
let hemi, groundM, rockM, matT, style = 'neon', sunOff = [-34, 46, 22], glowK = 1;
const STYLES = {
  neon: { n: 'Néon de nuit', hemi: [0x6f86ff, 0x2a1440, .95], sun: [0xaec4ff, 1.35], off: [-30, 50, 18], bg: 0x05040c, exp: 1.3, tint: .5, glow: 2.6 },
  dusk: { n: 'Crépuscule', hemi: [0xffc7a6, 0x3a2440, 1.15], sun: [0xff9a55, 3.1], off: [-52, 26, 16], bg: 0x1a0d1c, exp: 1.2, tint: 1, glow: 1.1 },
  toon: { n: 'Bande dessinée', hemi: [0xffffff, 0x6a5a80, 1.5], sun: [0xffffff, 2.2], off: [-30, 48, 24], bg: 0x151022, exp: 1.05, tint: 1.25, glow: .8, toon: 1 },
};
let sun, glow, scorch, scorchN = 0, quality = 1;
const gcol = new THREE.Color();
let renderer, scene, camera, gl, fx, ctx, W = 1, Hh = 1, dpr = 1;
let world = null, mat, instMat, S = null, me = 0;
const cam = { x: 30, y: 30, d: 26 };
const anim = new Map(), MELEE = { chain: 1, bat: 1, kat: 1, ham: 1 };
const geo = {}, inst = {}, bmesh = new Map(), scr = new Map(), seenB = new Set(), effects = [], texts = [], pings = [];
const dummy = new THREE.Object3D(), v3 = new THREE.Vector3(), ray = new THREE.Raycaster(), plane = new THREE.Plane(new THREE.Vector3(0, 1, 0), 0);
let fogTex, fogData, fogCur, miniBase, crystals, crIdx, lastFog = -1, shake = 0;

function init(glCanvas, fxCanvas) {
  gl = glCanvas; fx = fxCanvas; ctx = fx.getContext('2d');
  renderer = new THREE.WebGLRenderer({ canvas: gl, antialias: true, powerPreference: 'high-performance' });
  scene = new THREE.Scene(); scene.background = new THREE.Color(0x0d0a17);
  camera = new THREE.PerspectiveCamera(FOV, 1, 1, 400);
  renderer.toneMapping = THREE.ACESFilmicToneMapping; renderer.toneMappingExposure = 1.25;
  renderer.shadowMap.enabled = true; renderer.shadowMap.type = THREE.PCFSoftShadowMap;
  hemi = new THREE.HemisphereLight(0x9fb0ff, 0x3a2440, 1.25); scene.add(hemi);
  sun = new THREE.DirectionalLight(0xffe2c4, 2.6); sun.castShadow = true; sun.shadow.mapSize.set(2048, 2048); sun.shadow.bias = -0.0006; sun.shadow.normalBias = 0.04; scene.add(sun); scene.add(sun.target);
  // halos de lumière posés au sol et traces de brûlure
  const disc = (stops) => { const cv = document.createElement('canvas'); cv.width = cv.height = 64; const c = cv.getContext('2d'), g = c.createRadialGradient(32, 32, 0, 32, 32, 32); stops.forEach(([o, col]) => g.addColorStop(o, col)); c.fillStyle = g; c.fillRect(0, 0, 64, 64); return new THREE.CanvasTexture(cv); };
  const flat = new THREE.PlaneGeometry(1, 1).rotateX(-Math.PI / 2);
  glow = new THREE.InstancedMesh(flat, new THREE.MeshBasicMaterial({ map: disc([[0, 'rgba(255,255,255,.75)'], [.35, 'rgba(255,255,255,.28)'], [1, 'rgba(255,255,255,0)']]), transparent: true, blending: THREE.AdditiveBlending, depthWrite: false, toneMapped: false }), 500);
  glow.frustumCulled = false; glow.renderOrder = 2; glow.setColorAt(0, new THREE.Color()); scene.add(glow);
  scorch = new THREE.InstancedMesh(flat, new THREE.MeshBasicMaterial({ map: disc([[0, 'rgba(6,4,10,.85)'], [.5, 'rgba(10,6,14,.55)'], [1, 'rgba(10,6,14,0)']]), transparent: true, depthWrite: false }), 80);
  scorch.frustumCulled = false; scorch.renderOrder = 1; scorch.count = 0; scene.add(scorch);
  mat = new THREE.MeshLambertMaterial({ vertexColors: true, flatShading: true });
  instMat = mat;
  const gm = new THREE.DataTexture(new Uint8Array([70, 70, 70, 255, 150, 150, 150, 255, 255, 255, 255, 255]), 3, 1); gm.minFilter = gm.magFilter = THREE.NearestFilter; gm.needsUpdate = true;
  matT = new THREE.MeshToonMaterial({ vertexColors: true, gradientMap: gm }); mat.userData.unit = matT.userData.unit = 1;
  resize();
}
function resize() {
  const r = gl.parentElement.getBoundingClientRect(); W = Math.max(50, r.width | 0); Hh = Math.max(50, r.height | 0); dpr = Math.min(window.devicePixelRatio || 1, quality > 0 ? 2 : 1.25);
  renderer.setPixelRatio(dpr); renderer.setSize(W, Hh, false); camera.aspect = W / Hh; camera.updateProjectionMatrix();
  fx.width = W * dpr; fx.height = Hh * dpr;
}
const geom = (k, fac, lv) => { const id = k + fac + (lv || ''); return geo[id] || (geo[id] = MODEL[k](TEAM[fac], lv, fac).build()); };

function hash(x, y) { let h = (x * 374761393 + y * 668265263) ^ 0x5bf03635; h = Math.imul(h ^ (h >>> 13), 1274126177); return ((h ^ (h >>> 16)) >>> 0) / 4294967296; }
function load(state, side) {
  S = state; me = side;
  if (world) { scene.remove(world); world.traverse(o => { if (o.geometry && !Object.values(geo).includes(o.geometry)) o.geometry.dispose(); if (o.material && o.material.map) o.material.map.dispose(); }); }
  for (const k in inst) { scene.remove(inst[k]); inst[k].dispose(); delete inst[k]; }
  for (const m of bmesh.values()) scene.remove(m.g); bmesh.clear(); scr.clear(); seenB.clear(); effects.length = texts.length = pings.length = 0; lastFog = -1; scorch.count = scorchN = 0; anim.clear();
  world = new THREE.Group(); scene.add(world);
  const N = S.N, px = Math.min(16, Math.floor(1536 / N)), R = N * px, cv = document.createElement('canvas'); cv.width = cv.height = R; const c = cv.getContext('2d');
  // sol peint point par point : vase, croûte de sel, saumure, gravier, rouille
  const mask = f => { const a = new Float32Array(N * N), b = new Float32Array(N * N); for (let i = 0; i < N * N; i++) a[i] = f(i) ? 1 : 0; for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) { let t = 0, n = 0; for (let v = -1; v <= 1; v++) for (let u = -1; u <= 1; u++) { const X = x + u, Y = y + v; if (X >= 0 && Y >= 0 && X < N && Y < N) { const w = u || v ? 1 : 2; t += a[Y * N + X] * w; n += w; } } b[y * N + x] = t / n; } return b; };
  const mW = mask(i => S.ter[i] === 2), mR = mask(i => S.ter[i] === 1), mB = mask(i => S.ter[i] === 3), mC = mask(i => S.crm[i] > 0);
  const tab = new Float32Array(65536); for (let i = 0; i < 65536; i++) tab[i] = hash(i & 255, (i >> 8) + (S.seed & 1023));
  const vn = (x, y) => { const ix = Math.floor(x), iy = Math.floor(y); let u = x - ix, v = y - iy; u = u * u * (3 - 2 * u); v = v * v * (3 - 2 * v); const a = tab[(ix & 255) | ((iy & 255) << 8)], b = tab[((ix + 1) & 255) | ((iy & 255) << 8)], d = tab[(ix & 255) | (((iy + 1) & 255) << 8)], e = tab[((ix + 1) & 255) | (((iy + 1) & 255) << 8)]; return a + (b - a) * u + (d - a) * v + (a - b - d + e) * u * v; };
  const smp = (m, x, y) => { x = Z.clamp(x - .5, 0, N - 1.001); y = Z.clamp(y - .5, 0, N - 1.001); const ix = x | 0, iy = y | 0, u = x - ix, v = y - iy, i = iy * N + ix; return m[i] * (1 - u) * (1 - v) + m[i + 1] * u * (1 - v) + m[i + N] * (1 - u) * v + m[i + N + 1] * u * v; };
  const im = c.createImageData(R, R), D = im.data;
  for (let py = 0; py < R; py++) for (let qx = 0; qx < R; qx++) {
    const x = qx / px, y = py / px, big = vn(x * .11, y * .11), mid = vn(x * .45 + 9, y * .45), fine = vn(x * 2.3, y * 2.3 + 5), grain = vn(x * 7, y * 7);
    let l = .62 + big * .5 + mid * .22 + fine * .12 + grain * .07, cr = 92, cg = 80, cb = 122; // vase mauve
    const salt = big * .7 + mid * .5; if (salt > .78) { const k = Math.min(1, (salt - .78) * 5); cr += 70 * k; cg += 72 * k; cb += 62 * k; } // croûte de sel
    const ridge = Math.abs(vn(x * .9 + 31, y * .9) - .5) + Math.abs(vn(x * 2.1, y * 2.1 + 17) - .5) * .5; if (ridge < .035) l *= .55 + ridge * 9; // craquelures
    l *= 1 - .1 * Math.sin((x + vn(x * .3, y * .3) * 6) * 2.6) * (big > .5 ? 1 : 0); // rides de sable
    const r = smp(mR, x, y), b = smp(mB, x, y), w = smp(mW, x, y) + (mid - .5) * .25, cc = smp(mC, x, y);
    if (r > .2) { const k = Math.min(1, (r - .2) * 2.2); cr += (58 - cr) * k; cg += (54 - cg) * k; cb += (82 - cb) * k; l *= 1 - .25 * k + grain * .3 * k; }
    if (b > .2) { const k = Math.min(1, (b - .2) * 2); cr += (150 - cr) * k * .7; cg += (78 - cg) * k * .7; cb += (52 - cb) * k * .7; }
    cr *= l; cg *= l; cb *= l;
    if (w > .3) { if (w < .46) { const k = (w - .3) / .16; cr *= 1 - .5 * k; cg *= 1 - .4 * k; cb *= 1 - .35 * k; } else { const dp = Math.min(1, (w - .46) * 3), sh = vn(x * 3 + 50, y * 1.2) > .72 ? 40 : 0; cr = 30 - 18 * dp + sh + (w < .5 ? 120 : 0); cg = 200 - 70 * dp + sh + (w < .5 ? 50 : 0); cb = 190 - 50 * dp + sh + (w < .5 ? 60 : 0); } }
    if (cc > .08) { const k = Math.min(1, cc * 1.6); cr += 190 * k; cg += 30 * k; cb += 150 * k; }
    const o = (py * R + qx) * 4; D[o] = cr; D[o + 1] = cg; D[o + 2] = cb; D[o + 3] = 255;
  }
  c.putImageData(im, 0, 0);
  const quad = (y, tex, extra) => { const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute([0, y, 0, N, y, 0, N, y, N, 0, y, N], 3)); g.setAttribute('uv', new THREE.Float32BufferAttribute([0, 0, 1, 0, 1, 1, 0, 1], 2)); g.setAttribute('normal', new THREE.Float32BufferAttribute([0, 1, 0, 0, 1, 0, 0, 1, 0, 0, 1, 0], 3)); g.setIndex([0, 2, 1, 0, 3, 2]); return new THREE.Mesh(g, new (extra ? THREE.MeshBasicMaterial : THREE.MeshLambertMaterial)(Object.assign({ map: tex }, extra))); };
  const tex = new THREE.CanvasTexture(cv); tex.flipY = false; tex.colorSpace = THREE.SRGBColorSpace; tex.anisotropy = 4; const ground = quad(0, tex); ground.receiveShadow = true; world.add(ground); groundM = ground.material;
  // rochers
  const rocks = []; for (let i = 0; i < N * N; i++) if (S.ter[i] === 1) rocks.push(i);
  const rm = new THREE.InstancedMesh(new THREE.IcosahedronGeometry(.78, 0), new THREE.MeshLambertMaterial({ flatShading: true }), rocks.length), col = new THREE.Color();
  rocks.forEach((i, j) => { const x = i % N, y = i / N | 0, h = hash(x, y), h2 = hash(y, x); dummy.position.set(x + .5 + (h - .5) * .3, .12, y + .5 + (h2 - .5) * .3); dummy.rotation.set(h * 3, h2 * 6, h * 2); dummy.scale.set(1, .7 + h2 * .9, 1); dummy.updateMatrix(); rm.setMatrixAt(j, dummy.matrix); rm.setColorAt(j, col.setHSL(.7 + h * .05, .12, .3 + h2 * .16)); });
  rm.castShadow = rm.receiveShadow = true; world.add(rm); rockM = rm.material; setStyle(style);
  for (const p of S.props) { const m = new THREE.Mesh(geo.bateau || (geo.bateau = MODEL.bateau().build()), unitMat()); m.position.set(p.x, -.05, p.y); m.rotation.set(.12, -p.a, .1); m.castShadow = m.receiveShadow = true; world.add(m); }
  // cristaux de lumen
  crIdx = S.crl.slice(); crystals = new THREE.InstancedMesh(new THREE.OctahedronGeometry(.3), new THREE.MeshLambertMaterial({ color: K.lumen, emissive: K.lumen, emissiveIntensity: .55, flatShading: true }), crIdx.length * 2); crystals.frustumCulled = false; world.add(crystals); syncCrystals();
  // brouillard de guerre
  fogData = new Uint8Array(N * N * 4); fogCur = new Float32Array(N * N).fill(me < 0 ? 0 : 245); fogTex = new THREE.DataTexture(fogData, N, N); fogTex.magFilter = fogTex.minFilter = THREE.LinearFilter;
  const fq = quad(.04, fogTex, { transparent: true, depthTest: false, depthWrite: false }); fq.renderOrder = 10; world.add(fq);
  // carte réduite
  miniBase = document.createElement('canvas'); miniBase.width = miniBase.height = N; const mc = miniBase.getContext('2d'), mi = mc.createImageData(N, N);
  for (let i = 0; i < N * N; i++) { const t = S.ter[i], q = t === 1 ? [36, 33, 52] : t === 2 ? [30, 170, 170] : t === 3 ? [110, 64, 48] : [78, 72, 100]; mi.data.set([q[0], q[1], q[2], 255], i * 4); } mc.putImageData(mi, 0, 0);
}
function syncCrystals() {
  const N = S.N;
  crIdx.forEach((i, j) => { const x = i % N, y = i / N | 0, f = S.cr[i] / S.crm[i], h = hash(x, y);
    for (let k = 0; k < 2; k++) { const s = f < .06 ? 0 : (.5 + f * .9) * (k ? .7 : 1); dummy.position.set(x + .5 + (k ? .25 : -.12) * (h > .5 ? 1 : -1), s * .32, y + .5 + (k ? -.2 : .12)); dummy.rotation.set(h * .5, h * 6 + k, .3 - h * .5); dummy.scale.set(s * .6, s * 1.9, s * .6); dummy.updateMatrix(); crystals.setMatrixAt(j * 2 + k, dummy.matrix); } });
  crystals.instanceMatrix.needsUpdate = true;
}
function syncFog(dt) {
  const N = S.N, V = S.vis[me], E = S.exp[me], k = Math.min(1, dt * 6); let ch = false;
  for (let i = 0; i < N * N; i++) { const t = me < 0 || V[i] ? 0 : E[i] ? 120 : 245, c = fogCur[i]; if (c !== t) { fogCur[i] = Math.abs(t - c) < 2 ? t : c + (t - c) * k; ch = true; } fogData[i * 4] = 8; fogData[i * 4 + 1] = 5; fogData[i * 4 + 2] = 18; fogData[i * 4 + 3] = fogCur[i]; }
  if (ch || lastFog < 0) { fogTex.needsUpdate = true; lastFog = 1; }
}
const visible = e => me < 0 || e.s === me || Z.sees(S, me, e);

function proj(x, h, y) { v3.set(x, h, y); const d = camera.position.distanceTo(v3); v3.project(camera); return [(v3.x + 1) / 2 * W, (1 - v3.y) / 2 * Hh, Hh / (2 * Math.tan(FOV * Math.PI / 360) * d)]; }
function pickGround(sx, sy) { ray.setFromCamera({ x: sx / W * 2 - 1, y: 1 - sy / Hh * 2 }, camera); const p = ray.ray.intersectPlane(plane, v3); return p ? { x: p.x, y: p.z } : null; }
function setCam() {
  const N = S.N; cam.d = Z.clamp(cam.d, 11, Math.min(70, N * .9)); cam.x = Z.clamp(cam.x, 0, N); cam.y = Z.clamp(cam.y, 0, N);
  const sx = shake > 0 ? (Math.random() - .5) * shake : 0, sy = shake > 0 ? (Math.random() - .5) * shake : 0;
  camera.position.set(cam.x + sx, Math.sin(PITCH) * cam.d, cam.y + Math.cos(PITCH) * cam.d + sy); camera.lookAt(cam.x + sx, 0, cam.y + sy); camera.updateMatrixWorld(); camera.updateProjectionMatrix();
  const R = cam.d * .95, sc = sun.shadow.camera; sun.target.position.set(cam.x, 0, cam.y - cam.d * .12); sun.position.set(cam.x + sunOff[0], sunOff[1], cam.y - cam.d * .12 + sunOff[2]); sc.left = -R; sc.right = R; sc.top = R; sc.bottom = -R; sc.near = 5; sc.far = 140; sc.updateProjectionMatrix(); sun.target.updateMatrixWorld();
}
function instance(k, fac) { const id = k + '|' + fac; if (!inst[id]) { const m = inst[id] = new THREE.InstancedMesh(geom(k, fac), unitMat(), Z.CAP + 20); m.frustumCulled = false; m.count = 0; m.castShadow = true; scene.add(m); } return inst[id]; }
function halo(x, y, size, hex, k) { if (glow.count >= 500) return; dummy.position.set(x, .03, y); dummy.rotation.set(0, 0, 0); dummy.scale.set(size, 1, size); dummy.updateMatrix(); glow.setMatrixAt(glow.count, dummy.matrix); glow.setColorAt(glow.count++, gcol.set(hex).multiplyScalar(k * glowK)); }
function put(k, fac, x, h, y, a, tilt) { const m = instance(k, fac); if (m.count >= Z.CAP + 20) return; dummy.position.set(x, h, y); dummy.rotation.set(0, -a, tilt || 0, 'YXZ'); dummy.scale.set(1, 1, 1); dummy.updateMatrix(); m.setMatrixAt(m.count++, dummy.matrix); }

/* ---------- une image ---------- */
function frame(al, now, dt, ui) {
  if (!S) return; shake = Math.max(0, shake - dt * 1.2); setCam();
  if (S.tick % 10 === 0) syncCrystals(); syncFog(dt);
  for (const k in inst) inst[k].count = 0; glow.count = 0;
  for (const k of S.strikes) halo(k.x, k.y, Z.ULT.r * (S.t > k.at ? 3.4 : 2.2), K.lumen, S.t > k.at ? 1.5 : .35 + .2 * Math.sin(now * 8));
  scr.clear(); const alive = new Set();
  for (const e of S.ents) {
    const d = T[e.t], fac = S.fac[e.s];
    if (d.b) {
      const vis = visible(e); if (vis) seenB.add(e.id); if (!seenB.has(e.id)) continue; alive.add(e.id);
      const lv = e.t === 'noyau' ? S.lv[e.s] : 0; let m = bmesh.get(e.id);
      if (!m || m.lv !== lv) { if (m) scene.remove(m.g); const g = new THREE.Mesh(geom(e.t, fac, lv), unitMat()); g.castShadow = g.receiveShadow = true; g.position.set(e.x, 0, e.y); if (e.t !== 'noyau' && e.t !== 'tourelle') g.rotation.y = 0; scene.add(g); m = { g, lv }; bmesh.set(e.id, m); }
      m.g.scale.y = e.prog < 1 ? .12 + .88 * e.prog : 1; if (e.prog >= 1) halo(e.x, e.y, d.size * 2.3 + 1, TEAM[fac], e.t === 'noyau' ? .5 : .32);
      if (e.t === 'tourelle' && e.prog >= 1) put('tourelle_t', fac, e.x, 0, e.y, e.ta);
      if (vis) { const p = proj(e.x, 0, e.y); scr.set(e.id, { x: p[0], y: p[1], s: p[2], e }); }
      continue;
    }
    if (!visible(e)) continue;
    let x = e.px + (e.x - e.px) * al, y = e.py + (e.y - e.py) * al, tilt = 0; const air = d.cls === 'a', walk = d.arm === 'inf' && (e.x !== e.px || e.y !== e.py);
    const h = air ? 1.7 + Math.sin(now * 2 + e.id) * .08 : d.cls === 'h' || e.t === 'drone' ? .06 + Math.sin(now * 5 + e.id) * .02 : walk ? Math.abs(Math.sin(now * 11 + e.id)) * .07 : 0;
    const at = anim.get(e.id); if (at !== undefined) { const q = (now - at) / .28; if (q >= 1) anim.delete(e.id); else { const k = Math.sin(q * Math.PI); x += Math.cos(e.a) * k * .28; y += Math.sin(e.a) * k * .28; tilt = -k * .55; } }
    else if (air) tilt = Math.sin(now * 1.5 + e.id) * .06; else if (walk) tilt = Math.sin(now * 11 + e.id) * .08;
    put(e.t, fac, x, h, y, e.a, tilt); if (d.arm !== 'inf') halo(x, y, d.r * 4.5, e.t === 'flammeuse' ? K.warn : TEAM[fac], air ? .25 : .45); if (e.t === 'char') put('char_t', fac, x, 0, y, e.ta);
    const p = proj(x, h, y); scr.set(e.id, { x: p[0], y: p[1], s: p[2], e, wx: x, wy: y, h });
  }
  for (const [id, m] of bmesh) if (!alive.has(id) || !S.map.get(id)) { scene.remove(m.g); bmesh.delete(id); }
  for (const k in inst) inst[k].instanceMatrix.needsUpdate = true; glow.instanceMatrix.needsUpdate = true; if (glow.instanceColor) glow.instanceColor.needsUpdate = true;
  renderer.render(scene, camera);
  overlay(now, dt, ui);
}

/* ---------- effets 2D par-dessus la 3D ---------- */
const WCOL = { chain: '#7ffcff', volt: '#7ffcff', bolt: '#6fb6ff', pist: '#fff2c4', flam: '#ff8a2a', bat: '#ffffff', ham: '#ffffff', kat: '#ffffff', kin: '#ffe08a', rail: '#9ff8ff', arc: '#c9a0ff', can: '#ffb066', mis: '#ffd0a0', pla: '#ff9a3d', las: '#ff5544' };
function event(e, now) {
  const N = S.N, seen = (x, y) => me < 0 || S.vis[me][Z.clamp(y | 0, 0, N - 1) * N + Z.clamp(x | 0, 0, N - 1)];
  if (e.k === 'shot') { if (!seen(e.x, e.y) && !seen(e.x2, e.y2)) return; if (MELEE[e.w] && e.id) anim.set(e.id, now); const d = Z.hyp(e.x2 - e.x, e.y2 - e.y), h1 = e.a1 || e.t === 'frelon' ? 1.7 : T[e.t].b ? .6 : .45, h2 = e.a2 ? 1.7 : e.b2 ? .5 : .3; effects.push({ k: 'shot', w: e.w, t0: now, dur: e.w === 'pla' ? .5 + d * .1 : e.w === 'mis' ? Math.max(.12, d * .09) : e.w === 'can' ? .14 : e.w === 'kin' || e.w === 'pist' ? .1 : e.w === 'flam' ? .38 : e.w === 'bolt' ? .16 : .22, x: e.x, y: e.y, h: h1, x2: e.x2, y2: e.y2, h2 }); }
  else if (e.k === 'boom') { if (seen(e.x, e.y)) effects.push({ k: 'boom', t0: now, dur: .45, x: e.x, y: e.y, h: e.a ? 1.7 : .2, r: e.r }); }
  else if (e.k === 'die') { if (seen(e.x, e.y)) { effects.push({ k: 'boom', t0: now, dur: e.b ? .9 : .5, x: e.x, y: e.y, h: .3, r: Math.max(.5, e.z * .7), big: 1 }); if (e.b) shake = Math.max(shake, .25); } if (e.t !== 'frelon') { dummy.position.set(e.x, .025, e.y); dummy.rotation.set(0, 0, 0); const z = Math.max(1.2, e.z * 2.2); dummy.scale.set(z, 1, z); dummy.updateMatrix(); scorch.setMatrixAt(scorchN % 80, dummy.matrix); scorchN++; scorch.count = Math.min(80, scorchN); scorch.instanceMatrix.needsUpdate = true; } }
  else if (e.k === 'dig') { if (seen(e.x, e.y)) effects.push({ k: 'spark', t0: now, dur: .4, x: e.x + Math.random() * .4 - .2, y: e.y, h: .4, c: '#ff8be6' }); }
  else if (e.k === 'cash') { if (e.s === me) texts.push({ t0: now, x: e.x, y: e.y, s: '+' + e.v, c: '#ff8be6' }); }
  else if (e.k === 'emp') { effects.push({ k: 'ring', t0: now, dur: .9, x: e.x, y: e.y, r: 4.2, c: '120,220,255' }); }
  else if (e.k === 'hack') { if (seen(e.x, e.y) || seen(e.x2, e.y2)) effects.push({ k: 'hack', t0: now, dur: .25, x: e.x, y: e.y, h: .5, x2: e.x2, y2: e.y2, h2: e.a2 ? 1.7 : .4 }); }
  else if (e.k === 'conv') { if (seen(e.x, e.y)) effects.push({ k: 'ring', t0: now, dur: .7, x: e.x, y: e.y, r: 1.2, c: '125,255,176' }); }
  else if (e.k === 'place' || e.k === 'built') { if (e.s === me) effects.push({ k: 'ring', t0: now, dur: .6, x: e.x, y: e.y, r: 1.6, c: '255,255,255' }); }
  else if (e.k === 'ult') { shake = 1.2; }
  else if (e.k === 'order') effects.push({ k: 'ring', t0: now, dur: .45, x: e.x, y: e.y, r: .7, c: e.c || '255,255,255', inv: 1 });
}
function ping(x, y, c, now) { pings.push({ x, y, c, t0: now }); }
function ship(c, x, y, w, col, fire) { // silhouette du Léviathan
  c.fillStyle = 'rgba(9,7,20,.95)'; c.beginPath(); c.moveTo(x - w, y - w * .02); c.lineTo(x - w * .72, y - w * .13); c.lineTo(x - w * .2, y - w * .15); c.lineTo(x - w * .12, y - w * .25); c.lineTo(x + w * .2, y - w * .25); c.lineTo(x + w * .3, y - w * .14); c.lineTo(x + w * .7, y - w * .1); c.lineTo(x + w, y); c.lineTo(x + w * .62, y + w * .1); c.lineTo(x + w * .12, y + w * .1); c.lineTo(x, y + w * .16); c.lineTo(x - w * .12, y + w * .1); c.lineTo(x - w * .78, y + w * .1); c.closePath(); c.fill();
  c.strokeStyle = col; c.lineWidth = 2; c.stroke(); c.fillStyle = col; for (let i = -6; i <= 6; i++) if (i) c.fillRect(x + i * w * .1 - 2, y + w * .03, 4, 3);
  c.fillStyle = '#fff3a8'; for (let i = -1; i <= 2; i++) c.fillRect(x + i * w * .07 - 3, y - w * .21, 5, 3);
  c.fillStyle = fire ? '#fff' : '#ff4fd8'; c.shadowColor = '#ff4fd8'; c.shadowBlur = 16; c.beginPath(); c.arc(x, y + w * .14, fire ? w * .06 : w * .03, 0, 7); c.fill(); c.beginPath(); c.arc(x - w, y + w * .02, w * .035, 0, 7); c.fill(); c.shadowBlur = 0;
}
function overlay(now, dt, ui) {
  const c = ctx; c.setTransform(dpr, 0, 0, dpr, 0, 0); c.clearRect(0, 0, W, Hh); c.lineCap = 'round';
  const sq = Math.sin(PITCH), ell = (x, y, r, s) => { c.beginPath(); c.ellipse(x, y, r * s, r * s * sq, 0, 0, 7); };
  // sélection et barres de vie
  for (const { x, y, s, e, h } of scr.values()) {
    const d = T[e.t], sel = ui.sel.has(e.id), r = d.b ? d.size * .62 : d.r * 1.5, gy = h ? y + h * s * Math.cos(PITCH) : y;
    if (sel) { c.strokeStyle = e.s === me ? '#fff' : '#ff6a5e'; c.lineWidth = 2; ell(x, gy, r, s); c.stroke(); }
    if (e.emp > S.t) { c.strokeStyle = `rgba(120,220,255,${.5 + .4 * Math.sin(now * 20)})`; c.lineWidth = 2; ell(x, y, r * .8, s); c.stroke(); }
    const top = y - (d.b ? (HEIGHT[e.t] || 1) * (e.prog < 1 ? .3 : 1) : d.arm === 'inf' ? .85 : 1) * s * .8 - 6, w = Math.max(18, r * s * 1.3);
    if (sel || e.hp < e.mhp - .5 || (d.b && e.prog < 1)) { const f = Z.clamp(e.hp / e.mhp, 0, 1); c.fillStyle = 'rgba(8,6,16,.8)'; c.fillRect(x - w / 2 - 1, top - 1, w + 2, 6); c.fillStyle = f > .5 ? '#52e07c' : f > .25 ? '#ffc23d' : '#ff4b40'; c.fillRect(x - w / 2, top, w * f, 4); }
    if (d.b && e.prog < 1 && e.s === me) { c.fillStyle = '#fff'; c.font = '600 12px "Chakra Petch",sans-serif'; c.textAlign = 'center'; c.fillText(Math.round(e.prog * 100) + ' %', x, top - 5); }
    if (e.kl >= 3 && e.s === me) { c.fillStyle = '#ffd866'; c.beginPath(); c.moveTo(x + w / 2 + 4, top - 2); c.lineTo(x + w / 2 + 10, top - 2); c.lineTo(x + w / 2 + 7, top + 5); c.fill(); }
    if (d.b && e.rep) { c.fillStyle = '#7dffb0'; c.font = '700 13px sans-serif'; c.textAlign = 'center'; c.fillText('+', x, top - 5 - (e.prog < 1 ? 12 : 0)); }
    if (sel && d.b && e.rx !== undefined) { const p = proj(e.rx, 0, e.ry); c.strokeStyle = 'rgba(255,255,255,.6)'; c.setLineDash([5, 5]); c.lineWidth = 1.5; c.beginPath(); c.moveTo(x, y); c.lineTo(p[0], p[1]); c.stroke(); c.setLineDash([]); ell(p[0], p[1], .35, p[2]); c.stroke(); }
  }
  // tirs, explosions
  for (let i = effects.length - 1; i >= 0; i--) {
    const f = effects[i], t = (now - f.t0) / f.dur; if (t >= 1) { effects.splice(i, 1); continue; }
    if (f.k === 'shot') {
      const a = proj(f.x, f.h, f.y), b = proj(f.x2, f.h2, f.y2), col = WCOL[f.w]; c.strokeStyle = col; c.fillStyle = col;
      if (f.w === 'flam') { for (let j = 0; j < 7; j++) { const q = Math.min(1, t * 1.6) * (j + 1) / 7, x = a[0] + (b[0] - a[0]) * q + Math.sin(j * 9 + f.t0 * 30) * 4, y = a[1] + (b[1] - a[1]) * q - q * 6, rr = (.12 + q * .42) * a[2] * (1 - t * .5); c.fillStyle = `rgba(255,${230 - j * 24},${90 - j * 12},${(1 - t) * .8})`; c.beginPath(); c.arc(x, y, rr, 0, 7); c.fill(); } }
      else if (f.w === 'chain' || f.w === 'volt') { c.globalAlpha = 1 - t; c.lineWidth = f.w === 'volt' ? 2.6 : 3; c.shadowColor = col; c.shadowBlur = 8; c.beginPath(); c.moveTo(a[0], a[1]); for (let j = 1; j < 5; j++) c.lineTo(a[0] + (b[0] - a[0]) * j / 5 + (Math.random() - .5) * 10, a[1] + (b[1] - a[1]) * j / 5 + (Math.random() - .5) * 10); c.lineTo(b[0], b[1]); c.stroke(); c.shadowBlur = 0; c.globalAlpha = 1; }
      else if (f.w === 'bat' || f.w === 'ham') { const rr = (f.w === 'ham' ? 1.1 : .4) * b[2] * (.3 + t); c.globalAlpha = 1 - t; c.lineWidth = f.w === 'ham' ? 3 : 2; c.beginPath(); for (let j = 0; j < 6; j++) { const an = j * 1.05 + f.t0; c.moveTo(b[0] + Math.cos(an) * rr * .4, b[1] + Math.sin(an) * rr * .3); c.lineTo(b[0] + Math.cos(an) * rr, b[1] + Math.sin(an) * rr * .7); } c.stroke(); c.globalAlpha = 1; }
      else if (f.w === 'kat') { const an = Math.atan2(b[1] - a[1], b[0] - a[0]); c.globalAlpha = 1 - t; c.lineWidth = 3; c.shadowColor = '#fff'; c.shadowBlur = 8; c.beginPath(); c.arc(a[0], a[1], Z.hyp(b[0] - a[0], b[1] - a[1]) + 4, an - 1 + t * .6, an + .4 + t * .6); c.stroke(); c.shadowBlur = 0; c.globalAlpha = 1; }
      else if (f.w === 'kin' || f.w === 'pist') { const q = t, q2 = Math.min(1, t + .35); c.lineWidth = 1.6; c.beginPath(); c.moveTo(a[0] + (b[0] - a[0]) * q, a[1] + (b[1] - a[1]) * q); c.lineTo(a[0] + (b[0] - a[0]) * q2, a[1] + (b[1] - a[1]) * q2); c.stroke(); }
      else if (f.w === 'rail' || f.w === 'las') { c.globalAlpha = 1 - t; c.lineWidth = (f.w === 'rail' ? 4 : 2.5) * (1 - t * .6); c.shadowColor = col; c.shadowBlur = 8; c.beginPath(); c.moveTo(a[0], a[1]); c.lineTo(b[0], b[1]); c.stroke(); c.shadowBlur = 0; c.globalAlpha = 1; }
      else if (f.w === 'arc') { c.globalAlpha = 1 - t; c.lineWidth = 1.8; c.beginPath(); c.moveTo(a[0], a[1]); for (let j = 1; j < 5; j++) c.lineTo(a[0] + (b[0] - a[0]) * j / 5 + (Math.random() - .5) * 9, a[1] + (b[1] - a[1]) * j / 5 + (Math.random() - .5) * 9); c.lineTo(b[0], b[1]); c.stroke(); c.globalAlpha = 1; }
      else { const arc = f.w === 'pla' ? Math.sin(t * Math.PI) * 2.2 * a[2] : 0, x = a[0] + (b[0] - a[0]) * t, y = a[1] + (b[1] - a[1]) * t - arc, r = (f.w === 'pla' ? .16 : f.w === 'mis' ? .09 : .07) * a[2]; c.shadowColor = col; c.shadowBlur = 10; c.beginPath(); c.arc(x, y, Math.max(1.5, r), 0, 7); c.fill(); c.shadowBlur = 0; if (f.w === 'can' && t < .5) { c.globalAlpha = 1 - t * 2; c.beginPath(); c.arc(a[0], a[1], .2 * a[2], 0, 7); c.fill(); c.globalAlpha = 1; } }
    } else if (f.k === 'boom') {
      const p = proj(f.x, f.h, f.y), r = f.r * p[2] * (.3 + t * .9), g = c.createRadialGradient(p[0], p[1], 0, p[0], p[1], r); g.addColorStop(0, `rgba(255,250,220,${1 - t})`); g.addColorStop(.4, `rgba(255,170,60,${(1 - t) * .9})`); g.addColorStop(1, 'rgba(255,60,30,0)'); c.fillStyle = g; c.beginPath(); c.arc(p[0], p[1], r, 0, 7); c.fill();
      if (f.big) { c.strokeStyle = `rgba(255,220,180,${1 - t})`; c.lineWidth = 2; ell(p[0], p[1], f.r * (.4 + t * 1.6), p[2]); c.stroke(); }
    } else if (f.k === 'ring') { const p = proj(f.x, 0, f.y); c.strokeStyle = `rgba(${f.c},${1 - t})`; c.lineWidth = 2.5; ell(p[0], p[1], f.r * (f.inv ? 1.4 - t : .2 + t), p[2]); c.stroke(); }
    else if (f.k === 'spark') { const p = proj(f.x, f.h + t * .5, f.y); c.fillStyle = f.c; c.globalAlpha = 1 - t; c.fillRect(p[0] - 1.5, p[1] - 1.5, 3, 3); c.globalAlpha = 1; }
    else if (f.k === 'hack') { const a = proj(f.x, f.h, f.y), b = proj(f.x2, f.h2, f.y2); c.strokeStyle = '#7dffb0'; c.lineWidth = 1.6; c.setLineDash([4, 5]); c.lineDashOffset = -now * 40; c.beginPath(); c.moveTo(a[0], a[1]); c.lineTo(b[0], b[1]); c.stroke(); c.setLineDash([]); }
  }
  for (let i = texts.length - 1; i >= 0; i--) { const f = texts[i], t = (now - f.t0) / 1.2; if (t >= 1) { texts.splice(i, 1); continue; } const p = proj(f.x, .8 + t, f.y); c.globalAlpha = 1 - t * t; c.fillStyle = f.c; c.font = '700 14px "Chakra Petch",sans-serif'; c.textAlign = 'center'; c.fillText(f.s, p[0], p[1]); c.globalAlpha = 1; }
  // frappes du Léviathan
  for (const k of S.strikes) {
    const p = proj(k.x, 0, k.y), left = k.at - S.t, col = CSS[S.fac[k.s]];
    if (left > 0) {
      c.strokeStyle = col; c.lineWidth = 3; c.setLineDash([10, 8]); c.lineDashOffset = now * 30; ell(p[0], p[1], Z.ULT.r, p[2]); c.stroke(); c.setLineDash([]);
      c.fillStyle = `rgba(255,60,60,${.1 + .08 * Math.sin(now * 8)})`; ell(p[0], p[1], Z.ULT.r, p[2]); c.fill(); c.lineWidth = 2; ell(p[0], p[1], Z.ULT.r * left / Z.ULT.delay, p[2]); c.stroke();
      c.fillStyle = '#fff'; c.font = '700 26px "Chakra Petch",sans-serif'; c.textAlign = 'center'; c.fillText(Math.ceil(left), p[0], p[1] + 9);
      const q = 1 - left / Z.ULT.delay, sx = -W * .3 + (p[0] + W * .3) * q, sy = p[1] - Hh * .42 * (1 - q * .3), sw = 150 + q * 80; // le vaisseau arrive
      ship(c, sx, sy, sw, col, 0);
    } else {
      const t = -left / Z.ULT.dur, w = (.5 + Math.random() * .25) * Z.ULT.r * p[2] * (t < .1 ? t * 10 : 1) * (1 - t * .5), g = c.createLinearGradient(p[0] - w, 0, p[0] + w, 0); g.addColorStop(0, 'rgba(255,79,216,0)'); g.addColorStop(.35, 'rgba(255,150,230,.7)'); g.addColorStop(.5, 'rgba(255,255,255,.95)'); g.addColorStop(.65, 'rgba(255,150,230,.7)'); g.addColorStop(1, 'rgba(255,79,216,0)');
      c.fillStyle = g; c.fillRect(p[0] - w, -10, w * 2, p[1] + 10); c.fillStyle = `rgba(255,220,250,${.75 * (1 - t)})`; ell(p[0], p[1], Z.ULT.r * (.8 + .2 * Math.random()), p[2]); c.fill();
      ship(c, p[0], Math.max(70, p[1] - Hh * .42 * .7), 230, col, 1);
      if (t < .15) { c.fillStyle = `rgba(255,255,255,${.6 * (1 - t / .15)})`; c.fillRect(0, 0, W, Hh); }
    }
  }
  // fantôme de construction, cible, cadre de sélection
  const g = ui.ghost;
  if (g) { const z = T[g.t].size, P = [[g.tx, g.ty], [g.tx + z, g.ty], [g.tx + z, g.ty + z], [g.tx, g.ty + z]].map(q => proj(q[0], 0, q[1])); c.fillStyle = g.ok ? 'rgba(90,255,150,.35)' : 'rgba(255,70,60,.4)'; c.strokeStyle = g.ok ? '#5aff96' : '#ff4b40'; c.lineWidth = 2; c.beginPath(); P.forEach((q, i) => i ? c.lineTo(q[0], q[1]) : c.moveTo(q[0], q[1])); c.closePath(); c.fill(); c.stroke();
    if (T[g.t].range) { const p = proj(g.tx + z / 2, 0, g.ty + z / 2); c.strokeStyle = 'rgba(255,255,255,.5)'; c.setLineDash([4, 6]); ell(p[0], p[1], T[g.t].range, p[2]); c.stroke(); c.setLineDash([]); } }
  const a = ui.aim; if (a) { const p = proj(a.x, 0, a.y); c.strokeStyle = a.ok ? '#ff4fd8' : '#888'; c.lineWidth = 3; ell(p[0], p[1], a.r, p[2]); c.stroke(); c.fillStyle = a.ok ? 'rgba(255,79,216,.18)' : 'rgba(120,120,120,.2)'; c.fill(); c.beginPath(); c.moveTo(p[0] - 12, p[1]); c.lineTo(p[0] + 12, p[1]); c.moveTo(p[0], p[1] - 12); c.lineTo(p[0], p[1] + 12); c.stroke(); }
  if (ui.box) { const b = ui.box; c.strokeStyle = '#fff'; c.fillStyle = 'rgba(255,255,255,.1)'; c.lineWidth = 1.5; c.fillRect(b.x0, b.y0, b.x1 - b.x0, b.y1 - b.y0); c.strokeRect(b.x0, b.y0, b.x1 - b.x0, b.y1 - b.y0); }
}

/* ---------- carte réduite ---------- */
let mfog = null;
function minimap(mc, now) {
  const N = S.N, c = mc.getContext('2d'), w = mc.width, k = w / N; c.imageSmoothingEnabled = false; c.drawImage(miniBase, 0, 0, w, w);
  c.fillStyle = '#ff4fd8'; for (const i of S.crl) if (S.cr[i] > 40 && (me < 0 || S.exp[me][i])) c.fillRect((i % N) * k, (i / N | 0) * k, k, k);
  if (me >= 0) { if (!mfog || mfog.width !== N) { mfog = document.createElement('canvas'); mfog.width = mfog.height = N; } const fc = mfog.getContext('2d'), im = fc.createImageData(N, N), V = S.vis[me], E = S.exp[me]; for (let i = 0; i < N * N; i++) { im.data[i * 4] = 8; im.data[i * 4 + 1] = 5; im.data[i * 4 + 2] = 18; im.data[i * 4 + 3] = V[i] ? 0 : E[i] ? 110 : 255; } fc.putImageData(im, 0, 0); c.drawImage(mfog, 0, 0, w, w); }
  for (const e of S.ents) { const d = T[e.t]; if (d.b ? !(e.s === me || seenB.has(e.id) || me < 0) : !visible(e)) continue; c.fillStyle = CSS[S.fac[e.s]]; const z = d.b ? d.size * k : Math.max(2.2, k * .9); c.fillRect(e.x * k - z / 2, e.y * k - z / 2, z, z); }
  for (const s of S.strikes) { c.strokeStyle = '#fff'; c.lineWidth = 1.5; c.beginPath(); c.arc(s.x * k, s.y * k, Z.ULT.r * k * (.6 + .4 * Math.sin(now * 8)), 0, 7); c.stroke(); }
  for (let i = pings.length - 1; i >= 0; i--) { const p = pings[i], t = (now - p.t0) / 2.5; if (t > 1) { pings.splice(i, 1); continue; } c.strokeStyle = p.c; c.lineWidth = 2; c.beginPath(); c.arc(p.x * k, p.y * k, 3 + ((t * 3) % 1) * 12, 0, 7); c.stroke(); }
  const P = [[0, 0], [W, 0], [W, Hh], [0, Hh]].map(q => pickGround(q[0], q[1])); if (P.every(Boolean)) { c.strokeStyle = '#fff'; c.lineWidth = 1; c.beginPath(); P.forEach((q, i) => i ? c.lineTo(q.x * k, q.y * k) : c.moveTo(q.x * k, q.y * k)); c.closePath(); c.stroke(); }
}

/* ---------- vignettes des cartes de production ---------- */
function icons(fac) {
  const cv = document.createElement('canvas'); cv.width = cv.height = 112; const out = {};
  const r = new THREE.WebGLRenderer({ canvas: cv, alpha: true, antialias: true }), sc = new THREE.Scene(), cm = new THREE.PerspectiveCamera(30, 1, .1, 50);
  sc.add(new THREE.HemisphereLight(0xcfd8ff, 0x3a2b4a, 1.6)); const sun = new THREE.DirectionalLight(0xffd9c2, 2.2); sun.position.set(-4, 8, 5); sc.add(sun);
  const list = Object.keys(T).map(k => [k, k, 0]).concat([['noyau2', 'noyau', 2], ['noyau3', 'noyau', 3]]);
  for (const [id, k, lv] of list) {
    const g = new THREE.Group(), m = new THREE.Mesh(geom(k, fac, lv), mat); g.add(m); if (k === 'char' || k === 'tourelle') g.add(new THREE.Mesh(geom(k + '_t', fac), mat));
    const bb = new THREE.Box3().setFromObject(g), sz = bb.getSize(new THREE.Vector3()), ct = bb.getCenter(new THREE.Vector3()), d = Math.max(sz.x, sz.y, sz.z) * 2.3 + .3;
    g.rotation.y = T[k].b ? .5 : -.6; sc.add(g); cm.position.set(0, ct.y + d * .55, d * .85); cm.lookAt(0, ct.y, 0); r.render(sc, cm); out[id] = cv.toDataURL(); sc.remove(g);
  }
  r.dispose(); const ext = r.getContext().getExtension('WEBGL_lose_context'); if (ext) ext.loseContext();
  return out;
}

const unitMat = () => STYLES[style].toon ? matT : mat;
function setStyle(k) {
  if (!STYLES[k]) k = 'dusk'; style = k; const y = STYLES[k];
  hemi.color.set(y.hemi[0]); hemi.groundColor.set(y.hemi[1]); hemi.intensity = y.hemi[2]; sun.color.set(y.sun[0]); sun.intensity = y.sun[1]; sunOff = y.off; glowK = y.glow;
  scene.background.set(y.bg); renderer.toneMappingExposure = y.exp; if (groundM) groundM.color.setScalar(y.tint); if (rockM) rockM.color.setScalar(Math.min(1.1, y.tint * 1.1));
  scene.traverse(o => { if (o.material && o.material.userData.unit) o.material = unitMat(); });
}
function setQuality(q) { quality = q; renderer.shadowMap.enabled = q > 0; sun.castShadow = q > 0; dpr = Math.min(window.devicePixelRatio || 1, q > 0 ? 2 : 1.25); resize(); scene.traverse(o => { if (o.material) o.material.needsUpdate = true; }); }
window.View = { setStyle, STYLES, setQuality, init, resize, load, frame, event, ping, proj, pickGround, minimap, icons, cam, scr, CSS, visible, size: () => [W, Hh], scale: () => Hh / (2 * Math.tan(FOV * Math.PI / 360) * cam.d), sinP: Math.sin(PITCH) };
})();
