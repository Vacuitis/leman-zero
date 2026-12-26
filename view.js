// Léman Zéro : affichage 3D (three.js) et effets dessinés par-dessus en 2D.
(function () {
'use strict';
const Z = window.Sim, T = Z.T;
const TEAM = { crazy: 0x8fe000, priest: 0x2f8bff, tough: 0xff8a1f, yakuza: 0xf0243e };
const CSS = { crazy: '#a6f02a', priest: '#4b9dff', tough: '#ff9a3d', yakuza: '#ff4d63' };
const { MODEL, HEIGHT, K, crease } = window.LZM;
const PITCH = 0.96, FOV = 32;

/* ---------- scène ---------- */
let rim, hemi, groundM, rockM, matT, style = 'dusk', sunOff = [-34, 46, 22], glowK = 1;
const STYLES = {
  neon: { n: 'Néon de nuit', hemi: [0x6f86ff, 0x2a1440, .95], sun: [0xaec4ff, 1.35], off: [-30, 50, 18], bg: 0x05040c, exp: 1.3, tint: .5, glow: 2.6 },
  edge: { n: 'Néon animé', hemi: [0x7fdcff, 0x8a2a98, 1.45], sun: [0xdcecff, 2.3], rim: [0xff2d9a, 1.7], off: [-30, 44, 20], bg: 0x0a0716, exp: 1.32, tint: .85, glow: 1.25, halo: .45, toon: 1, ink: 1, sat: 1.35, rain: 1, wet: 1, rock: .42 },
  dusk: { n: 'Crépuscule', hemi: [0xd9c8ff, 0x3a2440, 1.2], sun: [0xffab6e, 2.9], off: [-52, 26, 16], bg: 0x1a0d1c, exp: 1.2, tint: 1, glow: 1.1 },
  toon: { n: 'Bande dessinée', hemi: [0xffffff, 0x6a5a80, 1.5], sun: [0xffffff, 2.2], off: [-30, 48, 24], bg: 0x151022, exp: 1.05, tint: 1.25, glow: .8, toon: 1 },
};
let sun, glow, scorch, scorchN = 0, quality = 1, perf = 0, inkOn = true, pfN = 0, pfT = 0, pfLast = 0, pfHold = 0, onPerf = null;
const DPRS = [2, 1.5, 1.5, 1.15, 1]; // paliers du réglage automatique : netteté, puis reflets, puis ombres, puis halos
const gcol = new THREE.Color();
let renderer, scene, camera, gl, fx, ctx, W = 1, Hh = 1, dpr = 1;
let world = null, mat, instMat, S = null, me = 0;
const cam = { x: 30, y: 30, d: 26 };
const anim = new Map(), MELEE = { chain: 1, bat: 1, kat: 1, ham: 1 };
const ships = new Map(), fire = new Map(), corpses = [], geo = {}, inst = {}, bmesh = new Map(), scr = new Map(), seenB = new Set(), effects = [], texts = [], pings = [];
const dummy = new THREE.Object3D(), v3 = new THREE.Vector3(), ray = new THREE.Raycaster(), plane = new THREE.Plane(new THREE.Vector3(0, 1, 0), 0);
let fogTex, fogData, fogCur, miniBase, crystals, crIdx, lastFog = -1, shake = 0, punch = 0;

function init(glCanvas, fxCanvas) {
  gl = glCanvas; fx = fxCanvas; ctx = fx.getContext('2d');
  renderer = new THREE.WebGLRenderer({ canvas: gl, antialias: true, powerPreference: 'high-performance' });
  scene = new THREE.Scene(); scene.background = new THREE.Color(0x0d0a17);
  camera = new THREE.PerspectiveCamera(FOV, 1, 3, 400);
  renderer.toneMapping = THREE.ACESFilmicToneMapping; renderer.toneMappingExposure = 1.25;
  renderer.shadowMap.enabled = true; renderer.shadowMap.type = THREE.PCFSoftShadowMap;
  hemi = new THREE.HemisphereLight(0x9fb0ff, 0x3a2440, 1.25); scene.add(hemi);
  sun = new THREE.DirectionalLight(0xffe2c4, 2.6); sun.castShadow = true; sun.shadow.mapSize.set(2048, 2048); sun.shadow.bias = -0.0006; sun.shadow.normalBias = 0.04; scene.add(sun); scene.add(sun.target); rim = new THREE.DirectionalLight(0xff2d9a, 0); scene.add(rim); scene.add(rim.target); for (let i = 0; i < 8; i++) { const l = new THREE.PointLight(0xffffff, 0, 10, 2); plights.push(l); scene.add(l); }
  // halos de lumière posés au sol et traces de brûlure
  const disc = (stops) => { const cv = document.createElement('canvas'); cv.width = cv.height = 64; const c = cv.getContext('2d'), g = c.createRadialGradient(32, 32, 0, 32, 32, 32); stops.forEach(([o, col]) => g.addColorStop(o, col)); c.fillStyle = g; c.fillRect(0, 0, 64, 64); return new THREE.CanvasTexture(cv); };
  const flat = new THREE.PlaneGeometry(1, 1).rotateX(-Math.PI / 2);
  glow = new THREE.InstancedMesh(flat, new THREE.MeshBasicMaterial({ map: disc([[0, 'rgba(255,255,255,.75)'], [.35, 'rgba(255,255,255,.28)'], [1, 'rgba(255,255,255,0)']]), transparent: true, blending: THREE.AdditiveBlending, depthWrite: false, toneMapped: false }), 500);
  glow.frustumCulled = false; glow.renderOrder = 2; glow.setColorAt(0, new THREE.Color()); scene.add(glow);
  scorch = new THREE.InstancedMesh(flat, new THREE.MeshBasicMaterial({ map: disc([[0, 'rgba(6,4,10,.85)'], [.5, 'rgba(10,6,14,.55)'], [1, 'rgba(10,6,14,0)']]), transparent: true, depthWrite: false }), 80);
  scorch.frustumCulled = false; scorch.renderOrder = 1; scorch.count = 0; scene.add(scorch);
  mat = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: .58, metalness: .3 });
  { // reflets : un ciel de crépuscule simplifié sert d'environnement
    const env = new THREE.Scene(), sky = new THREE.Mesh(new THREE.SphereGeometry(20, 16, 8), new THREE.MeshBasicMaterial({ side: THREE.BackSide, vertexColors: true })), P = sky.geometry.attributes.position, col = [], c = new THREE.Color();
    for (let i = 0; i < P.count; i++) { const t = P.getY(i) / 20; c.set(t > .25 ? 0x5a4a9a : t > -.05 ? 0xffa066 : 0x2a1c30).multiplyScalar(t > -.05 && t <= .25 ? 2.2 : 1); col.push(c.r, c.g, c.b); }
    sky.geometry.setAttribute('color', new THREE.Float32BufferAttribute(col, 3)); env.add(sky);
    const pm = new THREE.PMREMGenerator(renderer); scene.environment = pm.fromScene(env, .04).texture; pm.dispose();
  }
  instMat = mat;
  const gm = new THREE.DataTexture(new Uint8Array([70, 70, 70, 255, 150, 150, 150, 255, 255, 255, 255, 255]), 3, 1); gm.minFilter = gm.magFilter = THREE.NearestFilter; gm.needsUpdate = true;
  matT = new THREE.MeshToonMaterial({ vertexColors: true, gradientMap: gm }); mat.userData.unit = matT.userData.unit = 1;
  resize();
}
function resize() {
  const r = gl.parentElement.getBoundingClientRect(); W = Math.max(50, r.width | 0); Hh = Math.max(50, r.height | 0); dpr = Math.min(window.devicePixelRatio || 1, quality > 0 ? DPRS[perf] : 1.25);
  renderer.setPixelRatio(dpr); renderer.setSize(W, Hh, false); camera.aspect = W / Hh; camera.updateProjectionMatrix();
  fx.width = W * dpr; fx.height = Hh * dpr;
}
const geom = (k, fac, lv) => { const id = k + fac + (lv || ''); if (geo[id]) return geo[id]; const [b, pose] = k.split('~'); LZM.pose = pose || ''; const g = MODEL[b](TEAM[fac], lv, fac).build(); LZM.pose = ''; return geo[id] = g; }; // « type~a » et « type~b » : images de marche

function hash(x, y) { let h = (x * 374761393 + y * 668265263) ^ 0x5bf03635; h = Math.imul(h ^ (h >>> 13), 1274126177); return ((h ^ (h >>> 16)) >>> 0) / 4294967296; }
function load(state, side) {
  S = state; me = side;
  if (world) { scene.remove(world); world.traverse(o => { if (o.geometry && !Object.values(geo).includes(o.geometry)) o.geometry.dispose(); if (o.material && o.material.map) o.material.map.dispose(); }); }
  for (const k in inst) { scene.remove(inst[k]); inst[k].dispose(); delete inst[k]; }
  for (const m of bmesh.values()) scene.remove(m.g); bmesh.clear(); scr.clear(); seenB.clear(); corpses.length = 0; fire.clear(); for (const m of ships.values()) scene.remove(m); ships.clear(); effects.length = texts.length = pings.length = 0; lastFog = -1; scorch.count = scorchN = 0; anim.clear();
  if (window.LZA && !!LZA.off !== (quality < 1)) { LZA.off = quality < 1; for (const k in geo) { geo[k].dispose(); delete geo[k]; } } // graphismes « économes » : formes simples à la prochaine partie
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
  const quad = (y, tex, extra) => { const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute([0, y, 0, N, y, 0, N, y, N, 0, y, N], 3)); g.setAttribute('uv', new THREE.Float32BufferAttribute([0, 0, 1, 0, 1, 1, 0, 1], 2)); g.setAttribute('normal', new THREE.Float32BufferAttribute([0, 1, 0, 0, 1, 0, 0, 1, 0, 0, 1, 0], 3)); g.setIndex([0, 2, 1, 0, 3, 2]); return new THREE.Mesh(g, new (extra ? THREE.MeshBasicMaterial : THREE.MeshStandardMaterial)(Object.assign({ map: tex }, extra || { roughness: .92, metalness: 0 }))); };
  const tex = new THREE.CanvasTexture(cv); tex.flipY = false; tex.colorSpace = THREE.SRGBColorSpace; tex.anisotropy = 4; const ground = quad(0, tex); ground.receiveShadow = true; world.add(ground); groundM = ground.material; noRefl.length = 0; noRefl.push(ground, glow, scorch);
  // sol mouillé : il renvoie l'image de la scène vue en miroir, plus fort dans les flaques
  groundM.onBeforeCompile = sh => { sh.uniforms.tRefl = wetU.t; sh.uniforms.wetK = wetU.k; sh.uniforms.wetR = wetU.r;
    sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\nuniform sampler2D tRefl; uniform float wetK; uniform vec2 wetR;\nfloat wh(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }\nfloat wn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3. - 2. * f); return mix(mix(wh(i), wh(i + vec2(1., 0.)), f.x), mix(wh(i + vec2(0., 1.)), wh(i + 1.), f.x), f.y); }')
      .replace('#include <emissivemap_fragment>', '#include <emissivemap_fragment>\nif (wetK > 0.) { vec2 wp = vMapUv * ' + N.toFixed(1) + '; float pud = smoothstep(.42, .62, wn(wp * .55) * .65 + wn(wp * 1.7) * .35); vec2 su = gl_FragCoord.xy / wetR; su.y = 1. - su.y; su += (vec2(wn(wp * 9.), wn(wp * 9. + 7.)) - .5) * .012 * (1. - pud); vec3 rf = texture2D(tRefl, su).rgb; totalEmissiveRadiance += rf * wetK * (.16 + .62 * pud); diffuseColor.rgb *= 1. - .35 * pud * step(.001, wetK); }'); };
  groundM.needsUpdate = true;
  // rochers
  const rocks = []; for (let i = 0; i < N * N; i++) if (S.ter[i] === 1) rocks.push(i);
  const rmat = new THREE.MeshStandardMaterial({ roughness: .9, metalness: 0 }), col = new THREE.Color(), deco = window.LZA && !LZA.off && LZA.d_box, pro = false; // rochers professionnels essayés puis écartés : deux fois plus lourds pour un gain à peine visible
  // rochers : quatre formes professionnelles tirées au sort (ou le bloc maison en graphismes économes)
  const rgeo = pro ? ['d_rock1', 'd_rock2', 'd_rock3', 'd_rock4'].map(n => geo[n] || (geo[n] = new LZM.Mesher().raw(n, () => 0xffffff, 1.25).build())) : [rockGeo()];
  rgeo.forEach((g, v) => { const list = rocks.filter(i => !pro || (hash(i % N, (i / N | 0) + 7) * 4 | 0) === v); if (!list.length) return; const rm = new THREE.InstancedMesh(g, rmat, list.length);
    list.forEach((i, j) => { const x = i % N, y = i / N | 0, h = hash(x, y), h2 = hash(y, x); dummy.position.set(x + .5 + (h - .5) * .3, pro ? -.08 : .12, y + .5 + (h2 - .5) * .3); dummy.rotation.set(pro ? 0 : h * 3, h2 * 6, pro ? 0 : h * 2); const k = pro ? .85 + h * .5 : 1; dummy.scale.set(k, pro ? .6 + h2 * .7 : .7 + h2 * .9, k); dummy.updateMatrix(); rm.setMatrixAt(j, dummy.matrix); rm.setColorAt(j, col.setHSL(.7 + h * .05, .12, .3 + h2 * .16)); });
    rm.castShadow = rm.receiveShadow = true; world.add(rm); });
  rockM = rmat; setStyle(style);
  // décor des zones d'épaves (infranchissables) : caisses, climatiseurs, serveurs, tuyaux, paraboles, enseignes, lampadaires
  if (deco) { const paint = (nm, hex) => nm === 'Orange' ? K.rust : nm === 'Texture_Signs' ? [K.lumen, 2.2] : nm === 'Screen' ? [K.cyan, 2.6] : nm === 'Light' ? [K.win, 3.2] : null, kinds = [['d_box', .8], ['d_ac', .62], ['d_comp', .6], ['d_pipe', .95], ['d_dish', .8], ['d_sign', .9], ['d_lamp', .75], ['n_0', 1], ['n_1', 1], ['n_2', 1]];
    // enseignes au néon faites maison : un mât, un panneau sombre et des traits lumineux abstraits (aucun texte réel)
    const neon = v => { const c = [K.lumen, K.cyan, 0xffe14a][v], c2 = [K.cyan, 0xffe14a, K.lumen][v], m = new LZM.Mesher().cyl(.035, .05, 1.0, 6, 0x221f30, 0, .5, 0).box(.06, .46, .8, 0x15131f, 0, 1.2, 0); for (const sx of [-1, 1]) { m.box(.02, .03, .78, c, sx * .04, 1.42, 0, null, 2.8).box(.02, .03, .78, c, sx * .04, .98, 0, null, 2.8).box(.02, .44, .03, c, sx * .04, 1.2, .38, null, 2.8).box(.02, .44, .03, c, sx * .04, 1.2, -.38, null, 2.8); for (let i = 0; i < 4; i++) { const hh = hash(i + v * 7, v + 3); m.box(.02, .1 + hh * .2, .035, c2, sx * .04, 1.2 + (hash(v, i) - .5) * .1, -.26 + i * .17, null, 2.8); if (hh > .4) m.box(.02, .035, .12, c2, sx * .04, 1.1 + hh * .2, -.26 + i * .17, null, 2.8); } } return m.build(); };
    const tiles = []; for (let i = 0; i < N * N; i++) if (S.ter[i] === 3 ? hash(i % N + 3, i / N | 0) < .75 : S.ter[i] === 1 && hash(i % N + 3, i / N | 0) < .06) tiles.push(i);
    kinds.forEach(([n, sc], v) => { const list = tiles.filter(i => (hash((i / N | 0) + 11, i % N) * kinds.length | 0) === v); if (!list.length) return; const g = geo[n] || (geo[n] = n[0] === 'n' ? neon(+n[2]) : new LZM.Mesher().raw(n, paint, sc).build()), dm = new THREE.InstancedMesh(g, unitMat(), list.length);
      list.forEach((i, j) => { const x = i % N, y = i / N | 0, h = hash(x, y), h2 = hash(y, x); dummy.position.set(x + .5 + (h - .5) * .3, 0, y + .5 + (h2 - .5) * .3); dummy.rotation.set((h - .5) * (n === 'd_lamp' || n[0] === 'n' ? .1 : .3), h2 * 6.28, 0); dummy.scale.setScalar(.85 + h * .35); dummy.updateMatrix(); dm.setMatrixAt(j, dummy.matrix); });
      dm.castShadow = dm.receiveShadow = true; world.add(dm); }); }
  for (const p of S.props) { const m = new THREE.Mesh(geo.bateau || (geo.bateau = MODEL.bateau().build()), unitMat()); m.position.set(p.x, -.05, p.y); m.rotation.set(.12, -p.a, .1); m.castShadow = m.receiveShadow = true; world.add(m); }
  // cristaux de lumen
  crIdx = S.crl.slice(); crystals = new THREE.InstancedMesh(new THREE.OctahedronGeometry(.3), new THREE.MeshStandardMaterial({ color: K.lumen, emissive: K.lumen, emissiveIntensity: .7, roughness: .15, metalness: .1, flatShading: true }), crIdx.length * 2); crystals.frustumCulled = false; world.add(crystals); syncCrystals();
  // brouillard de guerre
  fogData = new Uint8Array(N * N * 4); fogCur = new Float32Array(N * N).fill(me < 0 ? 0 : 245); fogTex = new THREE.DataTexture(fogData, N, N); fogTex.magFilter = fogTex.minFilter = THREE.LinearFilter;
  const fq = quad(.04, fogTex, { transparent: true, depthTest: false, depthWrite: false }); fq.renderOrder = 10; world.add(fq); noRefl.push(fq);
  // carte réduite
  miniBase = document.createElement('canvas'); miniBase.width = miniBase.height = N; const mc = miniBase.getContext('2d'), mi = mc.createImageData(N, N);
  for (let i = 0; i < N * N; i++) { const t = S.ter[i], q = t === 1 ? [36, 33, 52] : t === 2 ? [30, 170, 170] : t === 3 ? [110, 64, 48] : [78, 72, 100]; mi.data.set([q[0], q[1], q[2], 255], i * 4); } mc.putImageData(mi, 0, 0);
}
function rockGeo() { // bloc arrondi et bosselé
  const g = new THREE.IcosahedronGeometry(.8, 1), P = g.attributes.position;
  for (let i = 0; i < P.count; i++) { const x = P.getX(i), y = P.getY(i), z = P.getZ(i), k = 1 + .22 * Math.sin(x * 5.1 + y * 3.3) * Math.cos(z * 4.7 + x * 2.1) + .1 * Math.sin(y * 9 + z * 7); P.setXYZ(i, x * k, y * k, z * k); }
  return crease(g, 70);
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
  const pd = cam.d * (1 - .14 * punch * punch); camera.position.set(cam.x + sx, Math.sin(PITCH) * pd, cam.y + Math.cos(PITCH) * pd + sy); camera.lookAt(cam.x + sx, 0, cam.y + sy); camera.updateMatrixWorld(); camera.updateProjectionMatrix();
  const R = cam.d * .95, sc = sun.shadow.camera; sun.target.position.set(cam.x, 0, cam.y - cam.d * .12); sun.position.set(cam.x + sunOff[0], sunOff[1], cam.y - cam.d * .12 + sunOff[2]); sc.left = -R; sc.right = R; sc.top = R; sc.bottom = -R; sc.near = 5; sc.far = 140; sc.updateProjectionMatrix(); sun.target.updateMatrixWorld(); rim.target.position.copy(sun.target.position); rim.position.set(cam.x - sunOff[0], sunOff[1] * .55, cam.y - sunOff[2] - 14); rim.target.updateMatrixWorld();
}
function instance(k, fac) { const id = k + '|' + fac; if (!inst[id]) { const m = inst[id] = new THREE.InstancedMesh(geom(k, fac), unitMat(), Z.CAP + 20); m.frustumCulled = false; m.count = 0; m.castShadow = true; scene.add(m); } return inst[id]; }
function halo(x, y, size, hex, k) { if (glow.count >= 500) return; dummy.position.set(x, .03, y); dummy.rotation.set(0, 0, 0); dummy.scale.set(size, 1, size); dummy.updateMatrix(); glow.setMatrixAt(glow.count, dummy.matrix); glow.setColorAt(glow.count++, gcol.set(hex).multiplyScalar(k * (STYLES[style].halo || glowK))); }
function put(k, fac, x, h, y, a, tilt) { const m = instance(k, fac); if (m.count >= Z.CAP + 20) return; dummy.position.set(x, h, y); dummy.rotation.set(0, -a, tilt || 0, 'YXZ'); dummy.scale.set(1, 1, 1); dummy.updateMatrix(); m.setMatrixAt(m.count++, dummy.matrix); }

/* ---------- une image ---------- */
function frame(al, now, dt, ui) {
  if (!S) return; shake = Math.max(0, shake - dt * 1.2); punch = Math.max(0, punch - dt * .7); setCam();
  if (S.tick % 10 === 0) syncCrystals(); syncFog(dt);
  for (const k in inst) inst[k].count = 0; glow.count = 0;
  // le Léviathan en volume : il arrive pendant le compte à rebours, se place au-dessus de la cible, puis repart
  const lv3 = window.LZA && !LZA.off && LZA.levi; if (lv3) { const live = new Set(); for (const k of S.strikes) { const id = k.x + '_' + k.y + '_' + k.at; live.add(id); let m = ships.get(id); if (!m) { const tc = TEAM[S.fac[k.s]]; m = new THREE.Mesh(new LZM.Mesher().raw('levi', (nm, hex) => { const r = parseInt(hex.slice(1, 3), 16), b = parseInt(hex.slice(5, 7), 16); return r > b + 60 ? [tc, 1.5] : r + b < 140 ? 0x5a5666 : null; }, 9).build(), unitMat()); m.castShadow = true; scene.add(m); ships.set(id, m); }
      const left = k.at - S.t, q = left > 0 ? 1 - left / Z.ULT.delay : 1, e = 1 - (1 - q) * (1 - q), out = left < -Z.ULT.dur * .6 ? (-left - Z.ULT.dur * .6) * 14 : 0; m.position.set(k.x - 46 * (1 - e) + out, 5 + Math.sin(now * 1.3) * .15, k.y - 3); m.rotation.set(0, Math.PI, Math.sin(now * .9) * .04); }
    for (const [id, m] of ships) if (!live.has(id)) { scene.remove(m); m.geometry.dispose(); ships.delete(id); } }
  for (const k of S.strikes) halo(k.x, k.y, Z.ULT.r * (S.t > k.at ? 3.4 : 2.2), K.lumen, S.t > k.at ? 1.5 : .35 + .2 * Math.sin(now * 8));
  scr.clear(); const alive = new Set();
  for (const e of S.ents) {
    const d = T[e.t], fac = S.fac[e.s];
    if (d.b) {
      const vis = visible(e); if (vis) seenB.add(e.id); if (!seenB.has(e.id)) continue; alive.add(e.id);
      const lv = e.t === 'noyau' ? S.lv[e.s] : 0; let m = bmesh.get(e.id);
      if (!m || m.lv !== lv || m.s !== e.s) { if (m) scene.remove(m.g); const g = new THREE.Mesh(geom(e.t, fac, lv), unitMat()); g.castShadow = g.receiveShadow = true; g.position.set(e.x, 0, e.y); if (e.t !== 'noyau' && e.t !== 'tourelle') g.rotation.y = 0; scene.add(g); m = { g, lv, s: e.s }; bmesh.set(e.id, m); }
      m.g.scale.y = e.prog < 1 ? .12 + .88 * e.prog : 1; if (e.prog >= 1) halo(e.x, e.y, d.size * 2.3 + 1, TEAM[fac], e.t === 'noyau' ? .5 : .32);
      if (e.t === 'tourelle' && e.prog >= 1) put('tourelle_t', fac, e.x, 0, e.y, e.ta);
      if (vis && quality > 0 && e.prog >= 1 && e.hp < e.mhp * .6 && effects.length < 260) { const k = 1 - e.hp / e.mhp, s = d.size * .35; if (Math.random() < dt * (2 + k * 9)) effects.push({ k: 'smoke', t0: now, dur: 1.6 + Math.random(), x: e.x + (Math.random() - .5) * s * 2, y: e.y + (Math.random() - .5) * s * 2, h: (HEIGHT[e.t] || 1) * .6, r: .35 + d.size * .12 }); if (k > .65 && Math.random() < dt * 7) effects.push({ k: 'flame', t0: now, dur: .5 + Math.random() * .3, x: e.x + (Math.random() - .5) * s * 2.4, y: e.y + (Math.random() - .5) * s * 2.4, h: (HEIGHT[e.t] || 1) * .45, r: .3 + d.size * .08 }); }
      if (vis) { const p = proj(e.x, 0, e.y); scr.set(e.id, { x: p[0], y: p[1], s: p[2], e }); }
      continue;
    }
    if (!visible(e)) continue;
    let x = e.px + (e.x - e.px) * al, y = e.py + (e.y - e.py) * al, tilt = 0; const air = d.cls === 'a', walk = d.arm === 'inf' && (e.x !== e.px || e.y !== e.py);
    const h = air ? 1.7 + Math.sin(now * 2 + e.id) * .08 : (d.cls === 'h' && d.arm !== 'inf') || e.t === 'drone' ? .06 + Math.sin(now * 5 + e.id) * .02 : walk ? Math.abs(Math.sin(now * 9 + e.id)) * .04 : 0; const pro = d.arm === 'inf' && window.LZA && !LZA.off, ft = pro ? fire.get(e.id) : undefined; if (ft !== undefined && now - ft > .24) fire.delete(e.id);
    const step = !pro ? '' : ft !== undefined && now - ft <= .3 ? '~k' + Math.min(2, (now - ft) * 10 | 0) : walk ? '~r' + (Math.floor(now * 13 + e.id * 1.3) & 7) : d.arm === 'inf' ? '~i' + (Math.floor(now * 4 + e.id * 1.7) & 3) : '';
    const at = anim.get(e.id); if (at !== undefined) { const q = (now - at) / .28; if (q >= 1) anim.delete(e.id); else { const k = Math.sin(q * Math.PI); x += Math.cos(e.a) * k * .28; y += Math.sin(e.a) * k * .28; tilt = -k * .55; } }
    else if (air) tilt = Math.sin(now * 1.5 + e.id) * .06; else if (walk) tilt = Math.sin(now * 9 + e.id) * .05;
    put(e.t + step, fac, x, h, y, e.a, tilt); if (d.arm !== 'inf') halo(x, y, d.r * 4.5, e.t === 'flammeuse' ? K.warn : TEAM[fac], air ? .25 : .45); if (e.t === 'char') put('char_t', fac, x, 0, y, e.ta);
    if (quality > 0 && d.arm !== 'inf' && e.hp < e.mhp * .45 && effects.length < 260 && Math.random() < dt * 5) effects.push({ k: 'smoke', t0: now, dur: 1.1 + Math.random() * .6, x, y, h: h + .4, r: .22 });
    const p = proj(x, h, y); scr.set(e.id, { x: p[0], y: p[1], s: p[2], e, wx: x, wy: y, h });
  }
  // les combattants tués tombent à la renverse, restent au sol, puis s'enfoncent
  for (let i = corpses.length - 1; i >= 0; i--) { const c = corpses[i], q = now - c.t0; if (q > 5) { corpses.splice(i, 1); continue; } put(c.t + '~d' + Math.min(3, q / .19 | 0), c.fac, c.x, -Math.max(0, q - 3.4) * .25, c.y, c.a, 0); }
  for (const [id, m] of bmesh) if (!alive.has(id) || !S.map.get(id)) { scene.remove(m.g); bmesh.delete(id); }
  for (const k in inst) inst[k].instanceMatrix.needsUpdate = true; glow.instanceMatrix.needsUpdate = true; if (glow.instanceColor) glow.instanceColor.needsUpdate = true;
  dynLights(now);
  if (quality > 0 && bloomOK !== false && perf < 4) bloomRender(); else renderer.render(scene, camera);
  autoPerf();
  overlay(now, dt, ui);
}

/* ---------- effets 2D par-dessus la 3D ---------- */
const WCOL = { chain: '#7ffcff', volt: '#7ffcff', bolt: '#6fb6ff', pist: '#fff2c4', flam: '#ff8a2a', bat: '#ffffff', ham: '#ffffff', kat: '#ffffff', kin: '#ffe08a', rail: '#9ff8ff', arc: '#c9a0ff', can: '#ffb066', mis: '#ffd0a0', pla: '#ff9a3d', las: '#ff5544' };
function event(e, now) {
  const N = S.N, seen = (x, y) => me < 0 || S.vis[me][Z.clamp(y | 0, 0, N - 1) * N + Z.clamp(x | 0, 0, N - 1)];
  if (e.k === 'shot') { if (!seen(e.x, e.y) && !seen(e.x2, e.y2)) return; if (MELEE[e.w] && e.id) anim.set(e.id, now); if (e.id) fire.set(e.id, now); const d = Z.hyp(e.x2 - e.x, e.y2 - e.y), h1 = e.a1 || e.t === 'frelon' ? 1.7 : T[e.t].b ? .6 : .45, h2 = e.a2 ? 1.7 : e.b2 ? .5 : .3; effects.push({ k: 'shot', w: e.w, t0: now, dur: e.w === 'pla' ? .5 + d * .1 : e.w === 'mis' ? Math.max(.12, d * .09) : e.w === 'can' ? .14 : e.w === 'kin' || e.w === 'pist' ? .1 : e.w === 'flam' ? .38 : e.w === 'bolt' ? .16 : .22, x: e.x, y: e.y, h: h1, x2: e.x2, y2: e.y2, h2 }); }
  else if (e.k === 'boom') { if (seen(e.x, e.y)) effects.push({ k: 'boom', t0: now, dur: .45, x: e.x, y: e.y, h: e.a ? 1.7 : .2, r: e.r }); }
  else if (e.k === 'die') { const body = !e.b && T[e.t].arm === 'inf' && window.LZA && !LZA.off && seen(e.x, e.y); if (body) { corpses.push({ t: e.t, fac: S.fac[e.s], x: e.x, y: e.y, a: e.a || 0, t0: now }); if (corpses.length > 70) corpses.shift(); } else if (seen(e.x, e.y)) { effects.push({ k: 'boom', t0: now, dur: e.b ? .9 : .5, x: e.x, y: e.y, h: .3, r: Math.max(.5, e.z * .7), big: 1 }); if (quality > 0) { const n = e.b ? 16 : 7; for (let i = 0; i < n; i++) { const an = Math.random() * 6.28, sp = (.6 + Math.random() * 1.6) * (e.b ? 1.5 : 1); effects.push({ k: 'debris', t0: now, dur: .7 + Math.random() * .7, x: e.x, y: e.y, vx: Math.cos(an) * sp, vy: Math.sin(an) * sp, vh: 2.5 + Math.random() * 3, sz: .05 + Math.random() * .09, hot: i % 3 === 0 }); } for (let i = 0; i < (e.b ? 9 : 3); i++) effects.push({ k: 'smoke', t0: now + i * .12, dur: 1.6 + Math.random(), x: e.x + (Math.random() - .5) * e.z * .7, y: e.y + (Math.random() - .5) * e.z * .7, h: .4, r: .4 + e.z * .18 }); if (e.b) for (let i = 1; i < 4; i++) effects.push({ k: 'boom', t0: now + i * .16, dur: .5, x: e.x + (Math.random() - .5) * e.z * .8, y: e.y + (Math.random() - .5) * e.z * .8, h: .5, r: e.z * .45 }); } if (e.b) shake = Math.max(shake, .25); } if (e.t !== 'frelon') { dummy.position.set(e.x, .025, e.y); dummy.rotation.set(0, 0, 0); const z = Math.max(1.2, e.z * 2.2); dummy.scale.set(z, 1, z); dummy.updateMatrix(); scorch.setMatrixAt(scorchN % 80, dummy.matrix); scorchN++; scorch.count = Math.min(80, scorchN); scorch.instanceMatrix.needsUpdate = true; } }
  else if (e.k === 'dig') { if (seen(e.x, e.y)) effects.push({ k: 'spark', t0: now, dur: .4, x: e.x + Math.random() * .4 - .2, y: e.y, h: .4, c: '#ff8be6' }); }
  else if (e.k === 'cash') { if (e.s === me) texts.push({ t0: now, x: e.x, y: e.y, s: '+' + e.v, c: '#ff8be6' }); }
  else if (e.k === 'emp') { effects.push({ k: 'ring', t0: now, dur: .9, x: e.x, y: e.y, r: 4.2, c: '120,220,255' }); }
  else if (e.k === 'hack') { if (seen(e.x, e.y) || seen(e.x2, e.y2)) effects.push({ k: 'hack', t0: now, dur: .25, x: e.x, y: e.y, h: .5, x2: e.x2, y2: e.y2, h2: e.a2 ? 1.7 : .4 }); }
  else if (e.k === 'conv') { if (seen(e.x, e.y)) effects.push({ k: 'ring', t0: now, dur: .7, x: e.x, y: e.y, r: 1.2, c: '125,255,176' }); }
  else if (e.k === 'place' || e.k === 'built') { if (e.s === me) effects.push({ k: 'ring', t0: now, dur: .6, x: e.x, y: e.y, r: 1.6, c: '255,255,255' }); }
  else if (e.k === 'ult') { shake = 1.6; punch = 1; }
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
  if (STYLES[style].rain && quality > 0) { const tt = performance.now() / 1000; c.strokeStyle = 'rgba(170,220,255,.2)'; c.lineWidth = 1; c.beginPath(); for (let i = 0; i < 150; i++) { const sp = 1.6 + (i * 37 % 10) / 9, ph = (tt * sp + i * .618) % 1, x = (i * 97.3 % (W + 80)) - 40 - ph * 26, y0 = ph * (Hh + 60) - 40, l = 16 + sp * 10; c.moveTo(x, y0); c.lineTo(x - l * .22, y0 + l); } c.stroke(); }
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
    const f = effects[i], t = (now - f.t0) / f.dur; if (t >= 1) { effects.splice(i, 1); continue; } if (t < 0) continue;
    if (f.k === 'smoke') { const p = proj(f.x + t * .5, f.h + t * 1.7, f.y), r = f.r * p[2] * (.5 + t * 1.3), g = c.createRadialGradient(p[0], p[1], 0, p[0], p[1], r), al = Math.min(1, t * 6) * (1 - t) * .55; g.addColorStop(0, `rgba(58,50,66,${al})`); g.addColorStop(.6, `rgba(40,34,48,${al * .7})`); g.addColorStop(1, 'rgba(30,26,38,0)'); c.fillStyle = g; c.beginPath(); c.arc(p[0], p[1], r, 0, 7); c.fill(); continue; }
    if (f.k === 'flame') { const p = proj(f.x, f.h + t * .8, f.y), r = f.r * p[2] * (1 - t * .6), g = c.createRadialGradient(p[0], p[1], 0, p[0], p[1], r); g.addColorStop(0, `rgba(255,240,170,${(1 - t) * .95})`); g.addColorStop(.5, `rgba(255,140,40,${(1 - t) * .7})`); g.addColorStop(1, 'rgba(255,60,20,0)'); c.globalCompositeOperation = 'lighter'; c.fillStyle = g; c.beginPath(); c.arc(p[0], p[1], r, 0, 7); c.fill(); c.globalCompositeOperation = 'source-over'; continue; }
    if (f.k === 'debris') { const q = t * f.dur, hh = Math.max(0, .3 + f.vh * q - 6 * q * q), p = proj(f.x + f.vx * q, hh, f.y + f.vy * q), s = Math.max(1.5, f.sz * p[2]); c.fillStyle = f.hot ? `rgba(255,${190 - t * 120 | 0},70,${1 - t * .6})` : `rgba(40,36,48,${1 - t * .5})`; c.save(); c.translate(p[0], p[1]); c.rotate(q * 9 + f.vx * 5); c.fillRect(-s, -s * .6, s * 2, s * 1.2); c.restore(); continue; }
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
      if (!(window.LZA && !LZA.off && LZA.levi)) ship(c, sx, sy, sw, col, 0);
    } else {
      const t = -left / Z.ULT.dur, w = (.5 + Math.random() * .25) * Z.ULT.r * p[2] * (t < .1 ? t * 10 : 1) * (1 - t * .5), g = c.createLinearGradient(p[0] - w, 0, p[0] + w, 0); g.addColorStop(0, 'rgba(255,79,216,0)'); g.addColorStop(.35, 'rgba(255,150,230,.7)'); g.addColorStop(.5, 'rgba(255,255,255,.95)'); g.addColorStop(.65, 'rgba(255,150,230,.7)'); g.addColorStop(1, 'rgba(255,79,216,0)');
      c.fillStyle = g; c.fillRect(p[0] - w, -10, w * 2, p[1] + 10); c.fillStyle = `rgba(255,220,250,${.75 * (1 - t)})`; ell(p[0], p[1], Z.ULT.r * (.8 + .2 * Math.random()), p[2]); c.fill();
      if (!(window.LZA && !LZA.off && LZA.levi)) ship(c, p[0], Math.max(70, p[1] - Hh * .42 * .7), 230, col, 1);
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
  hemi.color.set(y.hemi[0]); hemi.groundColor.set(y.hemi[1]); hemi.intensity = y.hemi[2]; sun.color.set(y.sun[0]); sun.intensity = y.sun[1]; sunOff = y.off; glowK = y.glow; rim.intensity = y.rim ? y.rim[1] : 0; if (y.rim) rim.color.set(y.rim[0]);
  scene.background.set(y.bg); renderer.toneMappingExposure = y.exp; if (groundM) { groundM.color.setScalar(y.tint); if (groundM.roughness !== undefined) { groundM.roughness = y.wet ? .5 : .92; groundM.metalness = y.wet ? .1 : 0; } } if (rockM) rockM.color.setScalar(y.rock || Math.min(1.1, y.tint * 1.1));
  scene.traverse(o => { if (o.material && o.material.userData.unit) o.material = unitMat(); });
}
/* ---------- lueurs néon : les zones très lumineuses débordent en halo ---------- */
let bloomOK, bl = null;
/* ---------- éclairage dynamique : tirs, explosions, flammes et frappes éclairent vraiment le décor autour d'eux ----------
   Huit lumières ponctuelles sont réattribuées à chaque image aux sources les plus fortes du moment. */
const plights = [], LCOL = { arc: 0x66f6ff, volt: 0x66f6ff, bolt: 0x7fb0ff, las: 0xff5a5a, pla: 0xff4fd8, rail: 0x9fd0ff, flam: 0xff7a30, chain: 0x66f6ff };
function dynLights(now) {
  const c = [];
  if (quality > 0 && S) { for (const e of effects) { const q = (now - e.t0) / e.dur; if (q < 0 || q > 1 || Math.abs(e.x - cam.x) > cam.d || Math.abs(e.y - cam.y) > cam.d) continue;
      if (e.k === 'boom') c.push([e.x, e.y, 1.1, (e.big ? 26 : 14) * (e.r || 1) * (1 - q), 0xffa040]); else if (e.k === 'flame') c.push([e.x, e.y, .8, 5 * (1 - q), 0xff7a30]);
      else if (e.k === 'shot') { if (now - e.t0 < .09) c.push([e.x, e.y, .7, 7, LCOL[e.w] || 0xffe9b0]); if (q > .7 && (e.w === 'pla' || e.w === 'can' || e.w === 'mis' || e.w === 'rail')) c.push([e.x2, e.y2, .6, 9, LCOL[e.w] || 0xffb060]); }
      else if (e.k === 'hack') c.push([e.x2, e.y2, 1, 6, 0x66f6ff]); }
    for (const k of S.strikes) c.push([k.x, k.y, 3, S.t > k.at ? 90 : 10 + 8 * Math.sin(now * 8), K.lumen]);
    c.sort((a, b) => b[3] - a[3]); }
  plights.forEach((l, i) => { const q = c[i]; if (q) { l.position.set(q[0], q[2], q[1]); l.intensity = q[3]; l.color.set(q[4]); l.distance = 6 + Math.sqrt(q[3]) * 1.2; } else l.intensity = 0; });
} const noRefl = [], wetU = { t: { value: null }, k: { value: 0 }, r: { value: new THREE.Vector2(1, 1) } }, rcam = new THREE.PerspectiveCamera();
function bloomInit() {
  const g = renderer.getContext(); if (!renderer.capabilities.isWebGL2 || !g.getExtension('EXT_color_buffer_float')) return bloomOK = false;
  const w = Math.max(2, W * dpr | 0), h = Math.max(2, Hh * dpr | 0), rt = (x, y, o) => new THREE.WebGLRenderTarget(x, y, Object.assign({ type: THREE.HalfFloatType, depthBuffer: false, minFilter: THREE.LinearFilter, magFilter: THREE.LinearFilter }, o));
  const vs = 'varying vec2 u; void main() { u = uv; gl_Position = vec4(position.xy, 0., 1.); }', mk = (fs, un) => new THREE.ShaderMaterial({ vertexShader: vs, fragmentShader: fs, uniforms: un, depthTest: false, depthWrite: false });
  if (bl) { for (const t of [bl.main, bl.a1, bl.b1, bl.a2, bl.b2, bl.refl]) t.dispose(); bl.main.depthTexture.dispose(); }
  bl = { w, h, main: rt(w, h, { depthBuffer: true, samples: 4, depthTexture: new THREE.DepthTexture(w, h) }), refl: rt(w >> 1, h >> 1, { depthBuffer: true }), a1: rt(w >> 1, h >> 1), b1: rt(w >> 1, h >> 1), a2: rt(w >> 3, h >> 3), b2: rt(w >> 3, h >> 3), cam: new THREE.OrthographicCamera(-1, 1, 1, -1, 0, 1), quad: new THREE.Mesh(new THREE.PlaneGeometry(2, 2)), sc: new THREE.Scene(),
    bright: mk('uniform sampler2D t; varying vec2 u; void main() { vec3 c = texture2D(t, u).rgb; float l = max(c.r, max(c.g, c.b)); gl_FragColor = vec4(c * smoothstep(.95, 1.6, l), 1.); }', { t: { value: null } }),
    blur: mk('uniform sampler2D t; uniform vec2 d; varying vec2 u; void main() { vec3 c = texture2D(t, u).rgb * .227; c += (texture2D(t, u + d * 1.385).rgb + texture2D(t, u - d * 1.385).rgb) * .316; c += (texture2D(t, u + d * 3.231).rgb + texture2D(t, u - d * 3.231).rgb) * .07; gl_FragColor = vec4(c, 1.); }', { t: { value: null }, d: { value: new THREE.Vector2() } }),
    mix: mk('precision highp float; uniform sampler2D t, b1, b2; uniform highp sampler2D dp; uniform float k, tm; uniform vec4 P; uniform vec2 px; varying vec2 u;\nfloat mh(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }\nfloat mn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3. - 2. * f); return mix(mix(mh(i), mh(i + vec2(1., 0.)), f.x), mix(mh(i + vec2(0., 1.)), mh(i + 1.), f.x), f.y); }\nhighp float lz(vec2 q) { highp float d = texture2D(dp, q).x; return P.y * P.z / (P.z - d * (P.z - P.y)); }\nvoid main() { vec3 c = texture2D(t, u).rgb;\nif (P.x > 0.) { float d = lz(u); vec2 o = px; float e = abs(lz(u + vec2(o.x, 0.)) + lz(u - vec2(o.x, 0.)) - 2. * d) + abs(lz(u + vec2(0., o.y)) + lz(u - vec2(0., o.y)) - 2. * d); c = mix(c, vec3(.012, .004, .03), smoothstep(.006, .02, e / d) * P.x); }\nc += (texture2D(b1, u).rgb * .55 + texture2D(b2, u).rgb * .75) * k;\nif (tm > 0.) { float mi = mn(u * vec2(2.2, 3.6) + vec2(tm * .05, tm * .02)) * .6 + mn(u * vec2(5., 8.) - vec2(tm * .08, 0.)) * .4; c += vec3(.16, .22, .34) * smoothstep(.45, .9, mi) * .22; }\nif (P.w != 1.) { float l = dot(c, vec3(.299, .587, .114)); c = max(mix(vec3(l), c, P.w), 0.); vec2 q = u - .5; c *= 1. - dot(q, q) * .55; }\ngl_FragColor = vec4(c, 1.);\n#include <tonemapping_fragment>\n#include <colorspace_fragment>\n}', { t: { value: null }, b1: { value: null }, b2: { value: null }, dp: { value: null }, tm: { value: 0 }, k: { value: 1 }, P: { value: new THREE.Vector4(0, 1, 100, 1) }, px: { value: new THREE.Vector2() } }) };
  bl.quad.frustumCulled = false; bl.sc.add(bl.quad); return bloomOK = true;
}
function bloomRender() {
  if (!bl || bl.w !== Math.max(2, W * dpr | 0) || bl.h !== Math.max(2, Hh * dpr | 0)) { if (!bloomInit()) return renderer.render(scene, camera); }
  const pass = (m, to) => { bl.quad.material = m; renderer.setRenderTarget(to); renderer.render(bl.sc, bl.cam); };
  const wet = STYLES[style].wet && perf < 2 ? 1 : 0; wetU.k.value = 0;
  if (wet) { // passe miroir : la même scène vue depuis sous le sol, sans le sol ni les voiles posés dessus
    rcam.copy(camera); rcam.position.y = -camera.position.y; rcam.up.set(0, 1, 0); rcam.lookAt(cam.x, 0, cam.y); rcam.updateMatrixWorld(); for (const o of noRefl) o.visible = false;
    renderer.setRenderTarget(bl.refl); renderer.render(scene, rcam); for (const o of noRefl) o.visible = true; wetU.t.value = bl.refl.texture; wetU.r.value.set(bl.w, bl.h); wetU.k.value = STYLES[style].wetK || 1; renderer.shadowMap.autoUpdate = false; }
  renderer.setRenderTarget(bl.main); renderer.render(scene, camera); renderer.shadowMap.autoUpdate = true;
  bl.bright.uniforms.t.value = bl.main.texture; pass(bl.bright, bl.a1);
  const blur = (from, to, x, y) => { bl.blur.uniforms.t.value = from.texture; bl.blur.uniforms.d.value.set(x / from.width, y / from.height); pass(bl.blur, to); };
  blur(bl.a1, bl.b1, 1, 0); blur(bl.b1, bl.a1, 0, 1); blur(bl.a1, bl.a2, 2, 0); blur(bl.a2, bl.b2, 0, 1); blur(bl.b2, bl.a2, 1, 0); blur(bl.a2, bl.b2, 0, 1);
  bl.mix.uniforms.t.value = bl.main.texture; bl.mix.uniforms.b1.value = bl.a1.texture; bl.mix.uniforms.b2.value = bl.b2.texture; bl.mix.uniforms.k.value = glowK; { const y = STYLES[style], m = bl.mix.uniforms; m.dp.value = bl.main.depthTexture; m.tm.value = y.rain ? performance.now() / 1000 % 10000 + 1 : 0; m.P.value.set(inkOn ? y.ink || 0 : 0, camera.near, camera.far, y.sat || 1); { const o = Math.max(1, Math.round(dpr * 1.25)); m.px.value.set(o / bl.w, o / bl.h); } } pass(bl.mix, null);
}
// Réglage automatique : si l'image descend sous 38 images par seconde pendant 3 secondes, on retire un palier d'effets (jamais l'inverse en cours de partie).
function autoPerf() { if (/noauto/.test(location.search)) return; const t = performance.now(); if (!pfLast || t - pfLast > 500) { pfLast = t; pfN = pfT = 0; return; } pfT += t - pfLast; pfLast = t; pfN++;
  if (pfT < 3000) return; const fps = pfN * 1000 / pfT; pfN = pfT = 0; if (t < pfHold || quality < 1 || perf >= 4) return;
  if (fps < 38) { setPerf(perf + 1); if (onPerf) onPerf(perf, fps); } }
function setPerf(p) { perf = Math.max(0, Math.min(4, p | 0)); pfHold = performance.now() + 4000; pfN = pfT = 0; setQuality(quality); }
function setQuality(q) { quality = q; renderer.shadowMap.enabled = q > 0 && perf < 3; sun.castShadow = q > 0 && perf < 3; dpr = Math.min(window.devicePixelRatio || 1, q > 0 ? DPRS[perf] : 1.25); resize(); scene.traverse(o => { if (o.material) o.material.needsUpdate = true; }); }
window.View = { setInk: v => { inkOn = !!v; }, setPerf, perf: () => perf, set onPerf(f) { onPerf = f; }, info: () => renderer.info.render, setStyle, STYLES, setQuality, init, resize, load, frame, event, ping, proj, pickGround, minimap, icons, cam, scr, CSS, visible, size: () => [W, Hh], scale: () => Hh / (2 * Math.tan(FOV * Math.PI / 360) * cam.d), sinP: Math.sin(PITCH) };
})();
