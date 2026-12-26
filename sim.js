// Léman Zéro : règles du jeu, sans affichage. Tout l'état tient dans un objet S sérialisable.
(function (root) {
'use strict';
const DT = 1 / 20;
const RES = 100; // réserve : nombre total de places d'unités de combat qu'un camp peut créer dans une partie (les drones n'y comptent pas)
const CAP = 50; // nombre maximal d'unités par camp

// Bâtiments : size = côté en cases, pw = énergie produite (+) ou consommée (-)
const T = {
  noyau:     { b: 1, n: 'Noyau', size: 3, hp: 2400, cost: 2000, time: 60, pw: 30, sight: 9, arm: 'bld', d: 'Cœur de la base. Produit les drones récolteurs.' },
  reacteur:  { b: 1, n: 'Réacteur', size: 2, hp: 650, cost: 300, time: 10, pw: 40, sight: 5, arm: 'bld', d: 'Fournit 40 d’énergie. Sans énergie, production et tourelles tournent au ralenti.' },
  raffinerie:{ b: 1, n: 'Raffinerie', size: 3, hp: 1000, cost: 700, time: 18, pw: -10, sight: 6, arm: 'bld', d: 'Reçoit le lumen, livrée avec un drone. Se pose aussi loin de la base, en terrain exploré.' },
  caserne:   { b: 1, n: 'Clinique', size: 2, hp: 800, cost: 400, time: 14, pw: -10, sight: 6, arm: 'bld', req: 'reacteur', d: 'Augmente des volontaires : produit et soigne l’infanterie.' },
  usine:     { b: 1, n: 'Usine', size: 3, hp: 1100, cost: 800, time: 22, pw: -20, sight: 6, arm: 'bld', req: 'raffinerie', d: 'Produit et répare motos, chars et drones de combat.' },
  tourelle:  { b: 1, n: 'Tourelle', size: 1, hp: 520, cost: 350, time: 10, pw: -8, sight: 8, arm: 'bld', req: 'caserne', w: 'las', dmg: 26, cd: 0.9, range: 6.5, air: 1, d: 'Laser défensif, efficace contre tout, y compris les volants.' },
  labo:      { b: 1, n: 'Labo', size: 2, hp: 800, cost: 900, time: 28, pw: -20, sight: 6, arm: 'bld', req: 'usine', d: 'Débloque Pirate, Mortier, améliorations et impulsion IEM.' },

  drone:     { n: 'Drone récolteur', at: 'noyau', hp: 320, sp: 2.3, cost: 400, time: 12, sight: 5, arm: 'veh', r: 0.42, cls: 'g', d: 'Récolte le lumen tout seul. À protéger.' },
  // commando unique de chaque faction : un seul exemplaire à la fois
  explo:     { n: 'Explorateur', at: 'noyau', uniq: 1, hp: 650, sp: 3.7, cost: 350, time: 14, sight: 12, arm: 'inf', r: 0.3, cls: 'h', w: 'pist', dmg: 9, cd: 0.3, range: 5.2, air: 1, run: 1, regen: 0.04, d: 'Commando unique. Rapide, résistant, voit loin, se soigne seul. Pirate un bâtiment ennemi affaibli (sous 35 %) en restant 5 s à côté.' },
  // infanterie de base, propre à chaque faction
  chaineur:  { n: 'Enchaîné', at: 'caserne', hp: 105, sp: 2.7, cost: 80, time: 5, sight: 7, arm: 'inf', r: 0.24, cls: 'g', w: 'chain', dmg: 13, cd: 0.6, range: 1.0, d: 'Motard à crête qui fouette à la chaîne électrifiée. Rapide, redoutable au contact, ne touche pas les volants.' },
  acolyte:   { n: 'Acolyte', at: 'caserne', hp: 60, sp: 1.9, cost: 100, time: 5, sight: 8, arm: 'inf', r: 0.24, cls: 'g', w: 'bolt', dmg: 11, cd: 0.7, range: 5.6, air: 1, d: 'Mage masqué aux yeux bleus. Tire des éclairs de loin, fragile au contact.' },
  cogneur:   { n: 'Cogneur', at: 'caserne', hp: 170, sp: 1.9, cost: 100, time: 6, sight: 7, arm: 'inf', r: 0.28, cls: 'g', w: 'bat', dmg: 21, cd: 0.9, range: 1.0, d: 'Colosse tatoué de métal, armé d’une batte. Encaisse beaucoup et défonce véhicules et bâtiments.' },
  kobun:     { n: 'Kobun', at: 'caserne', hp: 65, sp: 2.3, cost: 80, time: 5, sight: 7, arm: 'inf', r: 0.24, cls: 'g', w: 'pist', dmg: 5, cd: 0.28, range: 4.3, air: 1, d: 'Homme de main tatoué, un pistolet dans chaque main. Vif, bon contre infanterie et volants.' },
  percerail: { n: 'Percerail', at: 'caserne', hp: 58, sp: 1.8, cost: 140, time: 8, sight: 7, arm: 'inf', r: 0.24, cls: 'g', w: 'rail', dmg: 28, cd: 1.8, range: 6, air: 1, d: 'Robot bipède au canon électromagnétique. Tueur de chars, fragile.' },
  // élites, débloquées par le Labo
  dynamo:    { n: 'Dynamo', at: 'caserne', hp: 130, sp: 2.2, cost: 280, time: 13, sight: 8, arm: 'inf', r: 0.28, cls: 'g', w: 'volt', dmg: 20, cd: 1.1, range: 3.4, air: 1, jump: 2, req: 'labo', d: 'Porte un générateur sur le dos : son fouet lance un arc qui rebondit sur trois cibles.' },
  pirate:    { n: 'Hiérophante', at: 'caserne', hp: 70, sp: 2.0, cost: 300, time: 14, sight: 8, arm: 'inf', r: 0.26, cls: 'g', w: 'hack', dmg: 0, cd: 10, range: 5.5, air: 1, req: 'labo', d: 'Grand prêtre des machines : prend le contrôle d’un véhicule ou volant ennemi en 4 secondes.' },
  colosse:   { n: 'Colosse', pp: 2, at: 'caserne', hp: 460, sp: 1.6, cost: 320, time: 15, sight: 7, arm: 'inf', r: 0.4, cls: 'g', w: 'ham', dmg: 58, cd: 1.4, range: 1.1, aoe: 1.1, req: 'labo', d: 'Géant à la masse d’acier. Chaque coup frappe tout ce qui l’entoure et fend les blindages. Occupe 2 places.' },
  lame:      { n: 'Lame fantôme', at: 'caserne', hp: 100, sp: 3.3, cost: 260, time: 12, sight: 8, arm: 'inf', r: 0.24, cls: 'g', w: 'kat', dmg: 36, cd: 0.6, range: 1.0, req: 'labo', d: 'Assassin au katana, le plus rapide à pied. Découpe l’infanterie et les récolteurs.' },
  moto:      { n: 'Moto Ion', pp: 2, at: 'usine', hp: 140, sp: 4.4, cost: 190, time: 9, sight: 9, arm: 'veh', r: 0.36, cls: 'h', w: 'arc', dmg: 11, cd: 0.5, range: 3.8, air: 1, run: 1, d: 'Moto électrique à sustentation : très rapide, traverse l’eau, tire en roulant. Chasse les drones. Occupe 2 places.' },
  char:      { n: 'Mastodonte', pp: 3, at: 'usine', hp: 500, sp: 1.6, cost: 480, time: 16, sight: 7, arm: 'veh', r: 0.55, cls: 'g', w: 'can', dmg: 42, cd: 1.6, range: 5, tur: 1, run: 1, d: 'Char lourd. Encaisse et perce, mais ne vise pas les volants. Occupe 3 places.' },
  flammeuse: { n: 'Cracheuse', pp: 2, at: 'usine', hp: 175, sp: 4.2, cost: 200, time: 10, sight: 8, arm: 'veh', r: 0.36, cls: 'h', w: 'flam', dmg: 13, cd: 0.4, range: 2.6, aoe: 1.1, run: 1, d: 'Moto qui crache des flammes : brûle tout ce qui est groupé devant elle, infanterie et bâtiments en tête. Occupe 2 places.' },
  frelon:    { n: 'Frelon', pp: 2, at: 'usine', hp: 170, sp: 3.2, cost: 380, time: 15, sight: 9, arm: 'air', r: 0.45, cls: 'a', w: 'mis', dmg: 24, cd: 1.3, range: 4.2, air: 1, run: 1, d: 'Drone de combat volant. Ignore le relief, craint riveteurs et tourelles. Occupe 2 places.' },
  mortier:   { n: 'Mortier plasma', pp: 3, at: 'usine', hp: 180, sp: 1.4, cost: 450, time: 18, sight: 7, arm: 'veh', r: 0.5, cls: 'g', w: 'pla', dmg: 62, cd: 4, range: 9.5, min: 2.5, splash: 1.7, req: 'labo', d: 'Artillerie de siège à très longue portée. À escorter. Occupe 3 places.' },
};
for (const k in T) { T[k].k = k; if (T[k].b) T[k].hp = Math.round(T[k].hp * 1.45); }
const BUILD = ['reacteur', 'raffinerie', 'caserne', 'usine', 'tourelle', 'labo', 'noyau'];
const RESEARCH = {
  blindage:  { n: 'Nanoblindage', cost: 700, time: 40, d: 'Vos unités subissent 20 % de dégâts en moins.' },
  surtension:{ n: 'Surtension', cost: 700, time: 40, d: 'Vos unités infligent 20 % de dégâts en plus.' },
  soutes:    { n: 'Soutes élargies', cost: 500, time: 30, d: 'Les drones rapportent 30 % de lumen en plus.' },
};
// Efficacité des armes selon la cible
const MULT = {
  kin:  { inf: 1,   veh: 0.45, bld: 0.35, air: 1.0 },
  rail: { inf: 0.5, veh: 1.5,  bld: 0.7,  air: 1.1 },
  arc:  { inf: 1.1, veh: 0.6,  bld: 0.35, air: 0.7 },
  can:  { inf: 0.8, veh: 1,    bld: 1,    air: 0 },
  mis:  { inf: 0.8, veh: 1.1,  bld: 0.7,  air: 0.9 },
  pla:  { inf: 1.2, veh: 0.8,  bld: 1.8,  air: 0 },
  las:  { inf: 1,   veh: 1,    bld: 1,    air: 1.2 },
  chain:{ inf: 1.2, veh: 0.7,  bld: 0.4,  air: 0 },
  bat:  { inf: 1,   veh: 1.1,  bld: 1.1,  air: 0 },
  bolt: { inf: 1,   veh: 0.6,  bld: 0.4,  air: 1.1 },
  pist: { inf: 1,   veh: 0.45, bld: 0.3,  air: 1 },
  flam: { inf: 1.4, veh: 0.5,  bld: 1.2,  air: 0 },
  kat:  { inf: 1.4, veh: 0.6,  bld: 0.4,  air: 0 },
  volt: { inf: 1,   veh: 1.1,  bld: 0.5,  air: 1 },
  ham:  { inf: 1,   veh: 1.3,  bld: 1.5,  air: 0 },
};
const FACTIONS = {
  crazy:  { n: 'The Crazy', c: 'Vert acide', sp: 1.07, hp: 1, bonus: 'Unités 7 % plus rapides', style: 'Motards à crête, chaînes électrifiées et motos lance-flammes.', troops: ['chaineur', 'percerail', 'dynamo'], moto: 'flammeuse' },
  priest: { n: 'The Priests', c: 'Bleu', sp: 1, hp: 1.05, mk: 1.15, bonus: 'Production 15 % plus rapide, unités 5 % plus résistantes', style: 'Mages technologiques aux masques de métal et aux yeux bleus.', troops: ['acolyte', 'percerail', 'pirate'], moto: 'moto' },
  tough:  { n: 'The Tough', c: 'Orange', sp: 1, hp: 1.1, bonus: 'Unités 10 % plus résistantes', style: 'Baraqués aux tatouages de métal, qui règlent tout à la batte.', troops: ['cogneur', 'percerail', 'colosse'], moto: 'moto' },
  yakuza: { n: 'The Yakuzas', c: 'Rouge', sp: 1, hp: 1, eco: 1.08, bonus: 'Récolte de lumen +8 %', style: 'Clan tatoué : pistoleros en costume et assassins au katana.', troops: ['kobun', 'percerail', 'lame'], moto: 'moto' },
};
// Ultime propre à chaque faction : même vaisseau et même alerte, mais un profil de frappe différent
const ULTF = {
  crazy:  { n: 'Tempête de feu', d: 'Frappe puis incendie : la zone brûle encore 8 secondes.', dmg: 2100, burn: 8 },
  priest: { n: 'Jugement', d: 'Frappe, puis tout ce qui survit autour est paralysé 12 secondes.', dmg: 2300, stun: 12 },
  tough:  { n: 'Marteau', d: 'Brise-murs : dégâts accrus aux bâtiments, le Noyau encaisse moins bien.', dmg: 2600, bld: 1.25, unit: 0.7, core: 0.65 },
  yakuza: { n: 'Pluie de lames', d: 'Fauche les armées : dégâts accrus aux unités, moindres aux bâtiments.', dmg: 2600, bld: 0.8, unit: 1.7 },
};
for (const k in FACTIONS) FACTIONS[k].ult = ULTF[k];
for (const k in FACTIONS) FACTIONS[k].veh = ['drone', FACTIONS[k].moto, 'char', 'frelon', 'mortier'];
const allowed = (f, t) => T[t].b || t === 'explo' || FACTIONS[f].troops.includes(t) || FACTIONS[f].veh.includes(t);
const SIZE = { 2: 72, 3: 90, 4: 104 }; // côté de la carte selon le nombre de factions
// Niveaux du Noyau, puis ultime utilisable une seule fois
const CORE = {
  noyau2: { n: 'Noyau niveau 2', cost: 1200, time: 60, req: 'usine', d: 'Noyau renforcé, +20 d’énergie. Étape vers l’ultime.' },
  noyau3: { n: 'Noyau niveau 3', cost: 2500, time: 90, req: 'labo', d: 'Stade final : débloque la frappe du Léviathan, utilisable une seule fois.' },
};
const BIG = 0.5; // à plusieurs, les vagues partent plus tard et plus grosses
const ULT = { r: 6, delay: 9, dur: 3, dmg: 2600 };
const LEVELS = {
  facile:    { n: 'Facile', inc: 0.75, think: 2, first: 360, base: 450, grow: 220, drones: 3, tur: 2, core: 780 },
  normal:    { n: 'Normal', inc: 1, think: 1, first: 270, base: 900, grow: 420, drones: 6, tur: 5, core: 400 },
  difficile: { n: 'Difficile', inc: 1.3, think: 0.6, first: 200, base: 1100, grow: 600, drones: 8, tur: 7, core: 320 },
};

/* ---------- outils ---------- */
function rnd(S) { // générateur pseudo-aléatoire : une graine = une carte
  let t = (S.rs = (S.rs + 0x6D2B79F5) | 0);
  t = Math.imul(t ^ (t >>> 15), t | 1);
  t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
  return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
}
const hyp = (x, y) => Math.sqrt(x * x + y * y);
const clamp = (v, a, b) => v < a ? a : v > b ? b : v;

/* ---------- carte aléatoire ---------- */
function noiseGen(S, n, cell) {
  const g = Math.ceil(n / cell) + 2, v = [];
  for (let i = 0; i < g * g; i++) v.push(rnd(S));
  return (x, y) => {
    const fx = x / cell, fy = y / cell, ix = fx | 0, iy = fy | 0;
    let u = fx - ix, w = fy - iy; u = u * u * (3 - 2 * u); w = w * w * (3 - 2 * w);
    const a = v[iy * g + ix], b = v[iy * g + ix + 1], c = v[(iy + 1) * g + ix], d = v[(iy + 1) * g + ix + 1];
    return a + (b - a) * u + (c - a) * w + (a - b - c + d) * u * w;
  };
}
// Terrain : 0 vase, 1 roche, 2 eau, 3 épave. Carte symétrique pour que les camps soient à égalité.
function genMap(S) {
  const N = S.N, ter = S.ter = new Uint8Array(N * N), cr = S.cr = new Float32Array(N * N), crm = S.crm = new Float32Array(N * N);
  // images d'une case par symétrie : 2 positions en duel, 4 (quarts de tour) au-delà
  const Q = S.n > 2 ? 4 : 2, img = (x, y) => Q === 2 ? [[x, y], [N - 1 - x, N - 1 - y]] : [[x, y], [N - 1 - y, x], [N - 1 - x, N - 1 - y], [y, N - 1 - x]];
  const set = (x, y, v) => { if (x >= 0 && y >= 0 && x < N && y < N) for (const [a, b] of img(x, y)) ter[b * N + a] = v; };
  const m = 9 + rnd(S) * 3, far = N - 1 - m, k = rnd(S);
  let sx, sy;
  if (k < 0.4) { sx = m; sy = far; } else if (k < 0.8) { sx = far; sy = far; } else if (k < 0.9) { sx = N * (0.35 + rnd(S) * 0.3); sy = far; } else { sx = m; sy = N * (0.4 + rnd(S) * 0.2); }
  sx |= 0; sy |= 0;
  S.start = img(sx, sy).map(([x, y]) => ({ x, y }));
  const n1 = noiseGen(S, N, 9), n2 = noiseGen(S, N, 4), n3 = noiseGen(S, N, 11), n4 = noiseGen(S, N, 5);
  const rock = 0.60 + rnd(S) * 0.05, wat = 0.62 + rnd(S) * 0.06;
  for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
    const r = n1(x, y) * 0.7 + n2(x, y) * 0.3, w = n3(x, y) * 0.75 + n4(x, y) * 0.25;
    set(x, y, r > rock ? 1 : w > wat ? 2 : 0);
  }
  // épaves de bateaux
  S.props = [];
  for (let i = 0, tries = 0; i < 3 && tries < 80; tries++) {
    const x = 6 + (rnd(S) * (N - 12) | 0), y = 6 + (rnd(S) * (N - 12) | 0), h = rnd(S) < 0.5;
    if (S.start.some(q => hyp(x - q.x, y - q.y) < 14) || hyp(x - N / 2, y - N / 2) < 7) continue;
    for (let a = -2; a <= 2; a++) for (let b = -1; b <= 1; b++) set(x + (h ? a : b), y + (h ? b : a), Math.abs(b) < 1 ? 3 : 0);
    const an = (h ? 0 : Math.PI / 2) + (rnd(S) < 0.5 ? Math.PI : 0);
    img(x, y).forEach(([u, v], j) => S.props.push({ k: 'bateau', x: u + 0.5, y: v + 0.5, a: an + j * Math.PI * 2 / Q }));
    i++;
  }
  const clear = (cx, cy, r) => { for (let y = -r; y <= r; y++) for (let x = -r; x <= r; x++) if (x * x + y * y <= r * r) { set((cx | 0) + x, (cy | 0) + y, 0); } };
  clear(sx, sy, 8);
  // gisements de lumen
  S.fields = [];
  const field = (cx, cy, tiles, amt) => {
    clear(cx, cy, 3);
    const c = []; for (let y = -3; y <= 3; y++) for (let x = -3; x <= 3; x++) c.push([x, y, hyp(x, y) + rnd(S) * 1.3]);
    c.sort((a, b) => a[2] - b[2]);
    for (let i = 0; i < tiles; i++) {
      const x = (cx | 0) + c[i][0], y = (cy | 0) + c[i][1]; if (x < 1 || y < 1 || x >= N - 1 || y >= N - 1) continue;
      for (const [a, b] of img(x, y)) { const q = b * N + a; ter[q] = 0; cr[q] = crm[q] = amt; }
    }
    for (const [a, b] of img(cx, cy)) S.fields.push({ x: a + 0.5, y: b + 0.5 });
  };
  const toC = Math.atan2(N / 2 - sy, N / 2 - sx), side = rnd(S) < 0.5 ? 1 : -1;
  field(Math.round(sx + Math.cos(toC + side * 1.0) * 7.5), Math.round(sy + Math.sin(toC + side * 1.0) * 7.5), 14, 600);
  const extra = Math.round(N / (Q === 2 ? 18 : 30)); let placed = 0;
  for (let tr = 0; tr < 400 && placed < extra; tr++) {
    const x = 5 + (rnd(S) * (N - 10) | 0), y = 5 + (rnd(S) * (N - 10) | 0);
    if (S.fields.some(f => hyp(f.x - x, f.y - y) < 12) || hyp(x - N / 2, y - N / 2) < 6.5 || S.start.some(q => hyp(q.x - x, q.y - y) < 14)) continue;
    if (S.props.some(p => hyp(p.x - x, p.y - y) < 6)) continue;
    field(x, y, 9 + (rnd(S) * 4 | 0), 700); placed++;
  }
  // tout doit être atteignable au sol : on creuse un passage si besoin
  const reach = () => {
    const seen = new Uint8Array(N * N), st = [sy * N + sx]; seen[st[0]] = 1;
    while (st.length) {
      const i = st.pop(), x = i % N, y = i / N | 0;
      for (const [a, b] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const u = x + a, v = y + b, j = v * N + u; if (u >= 0 && v >= 0 && u < N && v < N && !seen[j] && ter[j] === 0) { seen[j] = 1; st.push(j); } }
    }
    return seen;
  };
  const carve = (x0, y0, x1, y1) => {
    const L = hyp(x1 - x0, y1 - y0), nx = -(y1 - y0) / L, ny = (x1 - x0) / L, amp = (rnd(S) - 0.5) * 12;
    for (let i = 0; i <= L * 2; i++) {
      const t = i / (L * 2), o = Math.sin(t * Math.PI) * amp, x = clamp(x0 + (x1 - x0) * t + nx * o, 2, N - 3) | 0, y = clamp(y0 + (y1 - y0) * t + ny * o, 2, N - 3) | 0;
      for (let a = -1; a <= 1; a++) for (let b = -1; b <= 1; b++) set(x + a, y + b, 0);
    }
    S.props = S.props.filter(p => ter[(p.y | 0) * N + (p.x | 0)] === 3);
  };
  for (const g of [...S.fields, ...S.start.slice(1)]) { const s = reach(); if (!s[(g.y | 0) * N + (g.x | 0)]) carve(sx, sy, g.x | 0, g.y | 0); }
  // au moins deux routes entre les bases
  for (const q of S.start.slice(1, 3)) carve(sx, sy, q.x, q.y);
  for (let i = 0; i < N * N; i++) if (cr[i] && ter[i]) cr[i] = crm[i] = 0;
  // débris d'épave restés seuls après creusement
  for (let i = 0; i < N * N; i++) if (ter[i] === 3 && !S.props.some(p => hyp(p.x - (i % N) - 0.5, p.y - (i / N | 0) - 0.5) < 3)) ter[i] = 0;
  // position de départ tirée au sort
  const k0 = rnd(S) * Q | 0, turn = a => a.slice(k0, Q).concat(a.slice(0, k0));
  S.start = turn(S.start); S.fields = turn(S.fields).concat(S.fields.slice(Q));
}

/* ---------- partie ---------- */
function create(o) {
  const n = o.n || 2, sides = [...Array(n).keys()], fill = v => sides.map(() => v), lvl = o.lvl || 'normal';
  const S = { v: 3, n, seed: o.seed | 0, rs: o.seed | 0, N: o.N || SIZE[n], t: 0, tick: 0, nid: 1, ents: [], proj: [], over: null, dead: fill(0),
    fac: o.fac || Object.keys(FACTIONS).slice(0, n), lvl, auto: o.auto || sides.map(s => s ? lvl : null),
    money: fill(1300), inc: fill(1), up: sides.map(() => ({})), emp: fill(0), lv: fill(1), ult: fill(0), strikes: [], st: sides.map(() => ({ kill: 0, lost: 0, lum: 0, made: 0, razed: 0 })), ai: fill(null) };
  S.res = fill(n === 2 ? 130 : RES + (n - 2) * 50); genMap(S); init(S); /* réserve : 100 places en duel, 150 à trois camps, 200 à quatre */ S.tide = Math.round((n > 2 ? 400 : 230) + rnd(S) * 80); // la marée de lumen arrive une fois par partie
  S.auto.forEach((l, s) => { if (l) { S.ai[s] = { l, next: s * 0.13, wave: 0, seen: {}, seenB: {}, gv: 0, razed: {} }; S.inc[s] = LEVELS[l].inc; } S.inc[s] *= FACTIONS[S.fac[s]].eco || 1; });
  for (const s of sides) {
    const p = S.start[s], b = addBuilding(S, s, 'noyau', p.x - 1, p.y - 1, true);
    const f = S.fields[s], a = Math.atan2(f.y - b.y, f.x - b.x);
    for (let i = 0; i < 2; i++) { const u = spawn(S, s, 'drone', b.x + Math.cos(a) * 2.6 + i * 0.6, b.y + Math.sin(a) * 2.6); u.o = { k: 'harvest' }; }
    spawn(S, s, 'explo', b.x - Math.cos(a) * 3.6, b.y - Math.sin(a) * 3.6);
    for (let i = 0; i < 3; i++) spawn(S, s, FACTIONS[S.fac[s]].troops[0], b.x - Math.cos(a) * 2.6 + i * 0.7, b.y - Math.sin(a) * 2.6);
  }
  vision(S);
  return S;
}
function init(S) { // données dérivées, reconstruites aussi après un chargement
  const n = S.N * S.N;
  S.occ = new Int32Array(n); S.vis = S.fac.map(() => new Uint8Array(n));
  S.exp = S.exp || S.fac.map(() => new Uint8Array(n));
  S.map = new Map(); S.ev = [];
  for (const e of S.ents) { S.map.set(e.id, e); if (T[e.t].b) stamp(S, e, e.id); }
  S.crl = []; for (let i = 0; i < n; i++) if (S.crm[i]) S.crl.push(i);
  S.pw = S.fac.map((_, s) => power(S, s));
}
const rle = a => { const o = []; for (let i = 0; i < a.length;) { let j = i; while (j < a.length && a[j] === a[i]) j++; o.push(a[i], j - i); i = j; } return o; };
const unrle = (o, A) => { for (let i = 0, p = 0; i < o.length; i += 2) { A.fill(o[i], p, p + o[i + 1]); p += o[i + 1]; } return A; };
function save(S) {
  const o = {}; for (const k in S) if (!['occ', 'vis', 'map', 'ev', 'crl', 'pw', 'ter', 'cr', 'crm', 'exp', 'cells'].includes(k)) o[k] = S[k];
  o.ter = rle(S.ter); o.cr = rle(Array.from(S.cr, Math.round)); o.crm = rle(S.crm); o.exp = S.exp.map(rle);
  return JSON.stringify(o, (k, v) => typeof v === 'number' && !Number.isInteger(v) ? Math.round(v * 1000) / 1000 : v);
}
function load(str) {
  const S = JSON.parse(str), n = S.N * S.N; if (S.v !== 3) throw new Error('version');
  S.ter = unrle(S.ter, new Uint8Array(n)); S.cr = unrle(S.cr, new Float32Array(n)); S.crm = unrle(S.crm, new Float32Array(n));
  S.exp = S.exp.map(e => unrle(e, new Uint8Array(n)));
  init(S); vision(S); return S;
}
function stamp(S, b, v) { const z = T[b.t].size; for (let y = 0; y < z; y++) for (let x = 0; x < z; x++) S.occ[(b.ty + y) * S.N + b.tx + x] = v; }
function addBuilding(S, s, t, tx, ty, done) {
  const d = T[t], b = { id: S.nid++, t, s, tx, ty, x: tx + d.size / 2, y: ty + d.size / 2, hp: done ? d.hp : d.hp * 0.1, mhp: d.hp, prog: done ? 1 : 0, q: [], cd: 0, a: 0, ta: 0, emp: 0, lh: -99 };
  b.a = 0; b.ta = Math.atan2(S.N / 2 - b.y, S.N / 2 - b.x);
  // les unités présentes sur l'emplacement s'écartent
  S.ents.push(b); S.map.set(b.id, b); stamp(S, b, b.id);
  for (const u of S.ents) if (!T[u.t].b && T[u.t].cls !== 'a' && u.x > tx - 0.1 && u.x < tx + d.size + 0.1 && u.y > ty - 0.1 && u.y < ty + d.size + 0.1) { const p = freeNear(S, u.x, u.y, T[u.t].cls); if (p) { u.x = p.x; u.y = p.y; } if (u.path) u.path = null; }
  // les chemins qui traversaient le bâtiment sont recalculés
  for (const u of S.ents) if (u.path && u.goal) { u.want = { ...u.goal }; }
  S.pw[s] = power(S, s);
  return b;
}
function spawn(S, s, t, x, y) {
  const d = T[t], f = FACTIONS[S.fac[s]], p = freeNear(S, x, y, d.cls) || { x, y };
  const u = { id: S.nid++, t, s, x: p.x, y: p.y, px: p.x, py: p.y, hp: d.hp * f.hp, mhp: d.hp * f.hp, a: rnd(S) * 6, ta: 0, cd: 0, emp: 0, lh: -99, kl: 0, o: { k: 'idle' }, hx: p.x, hy: p.y };
  if (t === 'drone') u.load = 0;
  S.ents.push(u); S.map.set(u.id, u); return u;
}
function power(S, s) { let p = 0, c = 0; for (const e of S.ents) if (e.s === s && T[e.t].b && e.prog >= 1 && e.hp > 0) { const v = T[e.t].pw + (e.t === 'noyau' ? (S.lv[s] - 1) * 20 : 0); if (v > 0) p += v; else c -= v; } return { p, c, low: c > p }; }
function pass(S, x, y, cls) {
  if (x < 0 || y < 0 || x >= S.N || y >= S.N) return false; if (cls === 'a') return true;
  const i = y * S.N + x, t = S.ter[i]; return !S.occ[i] && (t === 0 || (t === 2 && cls === 'h'));
}
function freeNear(S, x, y, cls, taken) {
  const cx = x | 0, cy = y | 0;
  if (!taken && pass(S, cx, cy, cls)) return { x, y };
  for (let r = 0; r < 14; r++) {
    let best = null, bd = 1e9;
    for (let b = -r; b <= r; b++) for (let a = -r; a <= r; a++) {
      if (Math.max(Math.abs(a), Math.abs(b)) !== r) continue; const u = cx + a, v = cy + b;
      if (!pass(S, u, v, cls) || (taken && taken.has(v * S.N + u))) continue;
      const d = hyp(u + 0.5 - x, v + 0.5 - y); if (d < bd) { bd = d; best = { x: u + 0.5, y: v + 0.5 }; }
    }
    if (best) return best;
  }
  return null;
}

/* ---------- recherche de chemin (A*) ---------- */
let G = null, F = null, C = null, ST = null, HP = null, HK = null, stampN = 0;
function findPath(S, x0, y0, gx, gy, reach, cls) {
  const N = S.N, n = N * N;
  if (!G || G.length !== n) { G = new Float32Array(n); C = new Int32Array(n); ST = new Int32Array(n); HP = new Int32Array(n * 8); HK = new Float32Array(n * 8); stampN = 0; }
  const s0 = clamp(y0 | 0, 0, N - 1) * N + clamp(x0 | 0, 0, N - 1), sn = ++stampN * 2; // sn = ouvert, sn+1 = fermé
  if (stampN > 1e9) { ST.fill(0); stampN = 0; }
  const H = i => { const dx = Math.abs(i % N + 0.5 - gx), dy = Math.abs((i / N | 0) + 0.5 - gy); return Math.max(dx, dy) + 0.414 * Math.min(dx, dy); };
  let len = 0;
  const push = (i, k) => { let c = len++; while (c > 0) { const p = (c - 1) >> 1; if (HK[p] <= k) break; HK[c] = HK[p]; HP[c] = HP[p]; c = p; } HK[c] = k; HP[c] = i; };
  const pop = () => { const r = HP[0]; const k = HK[--len], v = HP[len]; let c = 0; for (;;) { let l = c * 2 + 1; if (l >= len) break; if (l + 1 < len && HK[l + 1] < HK[l]) l++; if (HK[l] >= k) break; HK[c] = HK[l]; HP[c] = HP[l]; c = l; } HK[c] = k; HP[c] = v; return r; };
  G[s0] = 0; C[s0] = -1; ST[s0] = sn; push(s0, H(s0));
  let best = s0, bh = 1e9, end = -1;
  while (len) {
    const i = pop(); if (ST[i] === sn + 1) continue; ST[i] = sn + 1;
    const x = i % N, y = i / N | 0, h = hyp(x + 0.5 - gx, y + 0.5 - gy);
    if (h < bh) { bh = h; best = i; }
    if (h <= Math.max(reach, 0.72)) { end = i; break; }
    for (let b = -1; b <= 1; b++) for (let a = -1; a <= 1; a++) {
      if (!a && !b) continue; const u = x + a, v = y + b; if (!pass(S, u, v, cls)) continue;
      if (a && b && (!pass(S, u, y, cls) || !pass(S, x, v, cls))) continue;
      const j = v * N + u; if (ST[j] === sn + 1) continue;
      const g = G[i] + (a && b ? 1.414 : 1);
      if (ST[j] !== sn || g < G[j]) { G[j] = g; C[j] = i; ST[j] = sn; push(j, g + Math.max(0, H(j) - reach)); }
    }
  }
  const P = []; for (let i = end < 0 ? best : end; i >= 0; i = C[i]) P.push({ x: i % N + 0.5, y: (i / N | 0) + 0.5 });
  P.reverse(); P[0] = { x: x0, y: y0 };
  if (end >= 0 && reach < 0.1 && P.length > 1) P[P.length - 1] = { x: gx, y: gy };
  const out = []; let i = 0; // on tend la corde
  while (i < P.length - 1) { let j = Math.min(P.length - 1, i + 16); while (j > i + 1 && !line(S, P[i], P[j], cls)) j--; out.push(P[j]); i = j; }
  if (P.length === 1 && reach < 0.1 && end >= 0) out.push({ x: gx, y: gy });
  return out;
}
function line(S, a, b, cls) {
  if (cls === 'a') return true;
  const dx = b.x - a.x, dy = b.y - a.y, L = hyp(dx, dy), n = Math.ceil(L * 4), ox = -dy / (L || 1) * 0.33, oy = dx / (L || 1) * 0.33;
  for (let i = 1; i <= n; i++) { const x = a.x + dx * i / n, y = a.y + dy * i / n; if (!pass(S, x + ox | 0, y + oy | 0, cls) || !pass(S, x - ox | 0, y - oy | 0, cls)) return false; }
  return true;
}
const go = (u, x, y, reach) => { u.want = { x, y, r: reach || 0 }; };
const halt = u => { u.path = null; u.want = null; u.goal = null; };

/* ---------- vision ---------- */
function vision(S) {
  const N = S.N;
  for (const V of S.vis) V.fill(0);
  const nb = S.fac.map(() => 0), core = S.fac.map(() => 0); for (const e of S.ents) if (T[e.t].b) { nb[e.s]++; if (e.t === 'noyau') core[e.s] = 1; }
  const lit = (V, E, cx, cy, r) => { for (let y = Math.max(0, cy - r); y <= Math.min(N - 1, cy + r); y++) { const w = Math.sqrt(r * r - (y - cy) * (y - cy)) | 0, a = y * N + Math.max(0, cx - w), b = y * N + Math.min(N - 1, cx + w) + 1; V.fill(1, a, b); E.fill(1, a, b); } };
  for (const e of S.ents) {
    const d = T[e.t]; lit(S.vis[e.s], S.exp[e.s], e.x | 0, e.y | 0, d.b && e.prog < 1 ? 3 : d.sight);
    // un camp sans Noyau réduit à 3 bâtiments ne peut plus se cacher
    if (d.b && !core[e.s] && nb[e.s] <= 3) for (let s = 0; s < S.n; s++) if (s !== e.s) lit(S.vis[s], S.exp[s], e.x | 0, e.y | 0, 2);
  }
}
const sees = (S, s, e) => S.vis[s][clamp(e.y | 0, 0, S.N - 1) * S.N + clamp(e.x | 0, 0, S.N - 1)] === 1 || (T[e.t].b && T[e.t].size > 1 && [[e.tx, e.ty], [e.tx + T[e.t].size - 1, e.ty], [e.tx, e.ty + T[e.t].size - 1], [e.tx + T[e.t].size - 1, e.ty + T[e.t].size - 1]].some(p => S.vis[s][p[1] * S.N + p[0]]));
function dist(u, e) { // distance au bord de la cible
  const z = T[e.t].size; if (!z) return Math.max(0, hyp(u.x - e.x, u.y - e.y) - (T[e.t].r || 0) * 0.5);
  return hyp(Math.max(0, Math.abs(u.x - e.x) - z / 2), Math.max(0, Math.abs(u.y - e.y) - z / 2));
}

/* ---------- combat ---------- */
function canHit(u, e) {
  const d = T[u.t], f = T[e.t]; if (!d.w || e.s === u.s || e.hp <= 0) return false;
  if (d.w === 'hack') return !f.b && (f.arm === 'veh' || f.arm === 'air');
  return MULT[d.w][f.arm] > 0;
}
function hurt(S, e, v, by, side) {
  if (e.hp <= 0) return;
  if (!T[e.t].b && S.up[e.s].blindage) v *= 0.8;
  e.hp -= v; e.lh = S.t; if (by) { e.lx = by.x; e.ly = by.y; e.lb = by.id; }
  S.ev.push({ k: 'hit', id: e.id, s: e.s, x: e.x, y: e.y, b: T[e.t].b });
  if (e.hp <= 0) {
    const b = !!T[e.t].b; S.st[e.s].lost++; S.st[by ? by.s : side][b ? 'razed' : 'kill']++;
    if (by && by.kl !== undefined) by.kl++;
    S.ev.push({ k: 'die', t: e.t, s: e.s, a: e.a, x: e.x, y: e.y, b, z: T[e.t].size || T[e.t].r * 2 });
  }
}
function power1(S, u) { let m = 1; if (!T[u.t].b && S.up[u.s].surtension) m *= 1.2; if (u.kl >= 3) m *= 1.15; return m; }
function shoot(S, u, e) {
  const d = T[u.t], v = d.dmg * power1(S, u) * MULT[d.w][T[e.t].arm]; u.cd = d.cd * (0.92 + rnd(S) * 0.16);
  if (T[u.t].b && S.pw[u.s].low) u.cd *= 2.2;
  S.ev.push({ k: 'shot', w: d.w, s: u.s, id: u.id, t: u.t, x: u.x, y: u.y, x2: e.x, y2: e.y, a2: T[e.t].arm === 'air' ? 1 : 0, b2: T[e.t].b ? 1 : 0 });
  if (d.w === 'pla') { const fl = 0.5 + hyp(e.x - u.x, e.y - u.y) * 0.1; S.proj.push({ at: S.t + fl, x: e.x, y: e.y, d: d.dmg * power1(S, u), r: d.splash, s: u.s, id: u.id }); }
  else if (d.w === 'mis') S.proj.push({ at: S.t + hyp(e.x - u.x, e.y - u.y) * 0.09, tg: e.id, d: v, s: u.s, id: u.id });
  else {
    hurt(S, e, v, u);
    if (d.aoe) for (const f of near(S, e, d.aoe)) if (f !== e && f.s !== u.s && MULT[d.w][T[f.t].arm] > 0 && dist(e, f) < d.aoe) hurt(S, f, d.dmg * power1(S, u) * MULT[d.w][T[f.t].arm] * 0.6, u);
    if (d.jump) { let from = e; const done = new Set([e.id]); for (let k = 0; k < d.jump; k++) { let nx = null, bd = 2.8; for (const f of near(S, from, 3)) if (f.s !== u.s && f.hp > 0 && !done.has(f.id) && sees(S, u.s, f)) { const q = dist(from, f); if (q < bd) { bd = q; nx = f; } } if (!nx) break; done.add(nx.id); hurt(S, nx, d.dmg * power1(S, u) * MULT[d.w][T[nx.t].arm] * 0.6, u); S.ev.push({ k: 'shot', w: 'volt', s: u.s, t: u.t, x: from.x, y: from.y, x2: nx.x, y2: nx.y, a1: T[from.t].arm === 'air' ? 1 : 0, a2: T[nx.t].arm === 'air' ? 1 : 0 }); from = nx; } }
  }
}
function near(S, p, rad) { // entités voisines, par les cases de voisinage
  const out = [], W = S.cw, r = Math.ceil(rad / 4), cx = p.x / 4 | 0, cy = p.y / 4 | 0;
  for (let y = Math.max(0, cy - r); y <= Math.min(W - 1, cy + r); y++) for (let x = Math.max(0, cx - r); x <= Math.min(W - 1, cx + r); x++) for (const e of S.cells[y * W + x]) out.push(e);
  return out;
}
function acquire(S, u, range) {
  let best = null, bs = 1e9; const d = T[u.t];
  const r = Math.ceil(range / 4) + 1, cx = u.x / 4 | 0, cy = u.y / 4 | 0, W = S.cw;
  for (let y = Math.max(0, cy - r); y <= Math.min(W - 1, cy + r); y++) for (let x = Math.max(0, cx - r); x <= Math.min(W - 1, cx + r); x++) for (const e of S.cells[y * W + x]) {
    if (e.s === u.s || !canHit(u, e)) continue; const q = dist(u, e); if (q > range || (d.min && q < d.min)) continue; if (!sees(S, u.s, e)) continue;
    const f = T[e.t]; let sc = q; if (f.b && !f.w) sc += 7; if (e.t === 'drone') sc += d.cls === 'h' || u.t === 'lame' ? -3 : 2; if (d.w !== 'hack') sc -= MULT[d.w][f.arm] * 1.5; else sc -= f.cost / 200; if (u.tg === e.id) sc -= 1.2; sc += e.hp / e.mhp;
    if (sc < bs) { bs = sc; best = e; }
  }
  return best;
}
function turnTo(a, b, m) { let d = b - a; d = Math.atan2(Math.sin(d), Math.cos(d)); return Math.abs(d) < m ? b : a + Math.sign(d) * m; }
// Tire si possible, sinon s'approche. Renvoie true tant que la cible reste valable.
function engage(S, u, e, chase) {
  const d = T[u.t], q = dist(u, e), aim = Math.atan2(e.y - u.y, e.x - u.x);
  if (q <= d.range && !(d.min && q < d.min)) {
    if (chase) halt(u);
    u.ta = turnTo(u.ta, aim, 0.4); if (!d.tur && !u.path) u.a = turnTo(u.a, aim, 0.35);
    if (d.w === 'hack') {
      if (u.cd <= 0) {
        if (u.hk !== e.id) { u.hk = e.id; u.hp0 = 0; }
        u.hp0 += DT; if ((S.tick & 3) === 0) S.ev.push({ k: 'hack', s: u.s, x: u.x, y: u.y, x2: e.x, y2: e.y, a2: T[e.t].arm === 'air' ? 1 : 0, p: u.hp0 / 4 });
        if (u.hp0 >= 4) { S.st[e.s].lost++; S.st[u.s].kill++; e.s = u.s; u.kl++; halt(e); e.tg = 0; e.load = e.load || 0; e.o = e.t === 'drone' ? { k: 'harvest' } : { k: 'idle' }; e.hx = e.x; e.hy = e.y; e.g = 0; u.cd = d.cd; u.hk = 0; S.ev.push({ k: 'conv', s: u.s, x: e.x, y: e.y, t: e.t }); return false; }
      }
    } else if (u.cd <= 0) shoot(S, u, e);
  } else if (chase) {
    if (d.min && q < d.min) { if (!u.path && !u.want) go(u, u.x - Math.cos(aim) * 3, u.y - Math.sin(aim) * 3); }
    else if (!u.want && (!u.path || !u.goal || hyp(u.goal.x - e.x, u.goal.y - e.y) > 1.2)) { if (!u.rt || S.t > u.rt) { u.rt = S.t + 0.5; go(u, e.x, e.y, d.range * 0.88 + (d.b ? 0 : (T[e.t].size || 0) / 2)); } }
  }
  return true;
}

/* ---------- récolte ---------- */
function pickCrystal(S, u, ref) {
  const N = S.N, claim = new Set(); for (const e of S.ents) if (e.t === 'drone' && e !== u && e.o.k === 'harvest' && e.o.c !== undefined && e.s === u.s) claim.add(e.o.c);
  let best = -1, bs = 1e9; const E = S.exp[u.s];
  for (const i of S.crl) { if (S.cr[i] < 40 || !E[i] || claim.has(i) || S.occ[i]) continue; const x = i % N + 0.5, y = (i / N | 0) + 0.5; let sc = hyp(x - u.x, y - u.y) * 0.6 + (ref ? hyp(x - ref.x, y - ref.y) : 0); if (sc < bs) { bs = sc; best = i; } }
  return best;
}
function nearRef(S, u) { let b = null, d = 1e9; for (const e of S.ents) if (e.s === u.s && (e.t === 'raffinerie' || e.t === 'noyau') && e.prog >= 1) { const q = hyp(e.x - u.x, e.y - u.y); if (q < d) { d = q; b = e; } } return b; }
function harvest(S, u) {
  const o = u.o, N = S.N, cap = S.up[u.s].soutes ? 130 : 100;
  if (o.w && S.t < o.w) return;
  if (!o.st) o.st = u.load >= cap ? 'back' : 'find';
  if (o.st === 'find') {
    const ref = nearRef(S, u); let c = o.c !== undefined && S.cr[o.c] >= 40 && !S.occ[o.c] ? o.c : pickCrystal(S, u, ref);
    if (c < 0) { o.c = undefined; if (u.load > 0) o.st = 'back'; else o.w = S.t + 3; return; }
    o.c = c; o.st = 'go'; go(u, c % N + 0.5, (c / N | 0) + 0.5);
  } else if (o.st === 'go') {
    if (S.cr[o.c] <= 1 || S.occ[o.c]) { o.c = undefined; o.st = 'find'; return; }
    if (hyp(u.x - (o.c % N) - 0.5, u.y - (o.c / N | 0) - 0.5) < 0.9) { o.st = 'dig'; halt(u); }
    else if (!u.path && !u.want) { o.f = (o.f || 0) + 1; if (o.f > 4) { o.f = 0; o.c = undefined; o.w = S.t + 1; } o.st = 'find'; }
  } else if (o.st === 'dig') {
    const v = Math.min(17 * DT, S.cr[o.c], cap - u.load); S.cr[o.c] -= v; u.load += v;
    if ((S.tick + u.id) % 8 === 0) S.ev.push({ k: 'dig', x: o.c % N + 0.5, y: (o.c / N | 0) + 0.5 });
    if (u.load >= cap - 0.01) o.st = 'back'; else if (S.cr[o.c] <= 0.5) { o.c = undefined; o.st = 'find'; }
  } else if (o.st === 'back') {
    const ref = nearRef(S, u); if (!ref) { o.w = S.t + 2; return; }
    if (dist(u, ref) < 0.95) { halt(u); o.st = 'drop'; o.w = S.t + 0.8; o.ref = ref.id; }
    else if (!u.path && !u.want) go(u, ref.x, ref.y, T[ref.t].size / 2 + 0.65);
  } else if (o.st === 'drop') {
    const v = u.load * S.inc[u.s]; S.money[u.s] += v; S.st[u.s].lum += v; u.load = 0; o.st = 'find'; S.ev.push({ k: 'cash', s: u.s, x: u.x, y: u.y, v: Math.round(v) });
  }
}

/* ---------- commandes, communes au joueur et à l'ordinateur ---------- */
const def = t => T[t] || RESEARCH[t] || CORE[t];
const has = (S, s, t) => S.ents.some(e => e.s === s && e.t === t && e.prog >= 1);
const pop = (S, s) => { let n = 0; for (const e of S.ents) if (e.s === s) { if (!T[e.t].b) n += T[e.t].pp || 1; else for (const q of e.q) if (T[q.t]) n += T[q.t].pp || 1; } return n; };
function canPlace(S, s, t, tx, ty, margin) {
  const d = T[t], N = S.N, z = d.size;
  if (tx < 1 || ty < 1 || tx + z > N - 1 || ty + z > N - 1) return 'Hors de la carte';
  for (let y = 0; y < z; y++) for (let x = 0; x < z; x++) { const i = (ty + y) * N + tx + x; if (!S.exp[s][i]) return 'Zone inexplorée'; if (S.ter[i]) return 'Terrain impraticable'; if (S.occ[i]) return 'Emplacement occupé'; if (S.crm[i]) return 'Gisement de lumen'; }
  if (margin) for (let y = -1; y <= z; y++) for (let x = -1; x <= z; x++) { const i = (ty + y) * N + tx + x; if (S.occ[i] || S.crm[i]) return 'Trop serré'; }
  const cx = tx + z / 2, cy = ty + z / 2, lim = t === 'raffinerie' ? 18 : 7; let ok = false, any = false;
  for (const e of S.ents) {
    if (T[e.t].b) { if (e.s === s) { any = true; if (e.prog >= 1 && hyp(e.x - cx, e.y - cy) - T[e.t].size / 2 - z / 2 <= lim) ok = true; } }
    else if (e.s !== s && T[e.t].cls !== 'a' && S.vis[s][(e.y | 0) * N + (e.x | 0)] && e.x > tx - 0.2 && e.x < tx + z + 0.2 && e.y > ty - 0.2 && e.y < ty + z + 0.2) return 'Ennemi sur place';
  }
  return ok || !any ? '' : 'Trop loin de la base';
}
const cmd = {
  whyNot(S, s, t) { const d = def(t); if (CORE[t]) { const l = t === 'noyau2' ? 2 : 3; if (S.lv[s] >= l) return 'Acquis'; if (S.lv[s] < l - 1) return 'Requiert niveau 2'; if (!has(S, s, 'noyau')) return 'Requiert Noyau'; if (!has(S, s, d.req)) return 'Requiert ' + T[d.req].n; if (S.ents.some(e => e.s === s && e.t === 'noyau' && e.q.some(q => q.t === t))) return 'En cours'; } else if (T[t]) { if (!allowed(S.fac[s], t)) return 'Réservé à une autre faction'; if (d.at && !has(S, s, d.at)) return 'Requiert ' + T[d.at].n; if (d.req && !has(S, s, d.req)) return 'Requiert ' + T[d.req].n; if (!d.b && pop(S, s) + (T[t] && T[t].pp || 1) > CAP) return 'Maximum ' + CAP + ' unités'; if (T[t] && !d.b && t !== 'drone' && S.res && S.res[s] < (T[t].pp || 1)) return 'Réserve épuisée'; if (d.uniq && S.ents.some(e => e.s === s && (e.t === t || (e.q && e.q.some(q => q.t === t))))) return 'Un seul à la fois'; } else { if (!has(S, s, 'labo')) return 'Requiert Labo'; if (S.up[s][t]) return 'Acquis'; if (S.ents.some(e => e.s === s && e.t === 'labo' && e.q.some(q => q.t === t))) return 'En cours'; } if (S.money[s] < d.cost) return 'Lumen insuffisant'; return ''; },
  place(S, s, t, tx, ty) { const w = cmd.whyNot(S, s, t) || canPlace(S, s, t, tx, ty); if (w) return w; S.money[s] -= T[t].cost; const b = addBuilding(S, s, t, tx, ty, false); S.ev.push({ k: 'place', s, x: b.x, y: b.y }); return ''; },
  train(S, s, t) {
    const w = cmd.whyNot(S, s, t); if (w) return w; const d = def(t), at = CORE[t] ? 'noyau' : T[t] ? d.at : 'labo';
    let b = null; for (const e of S.ents) if (e.s === s && e.t === at && e.prog >= 1 && (!b || e.q.length < b.q.length)) b = e;
    if (b.q.length >= 8) return 'File pleine'; S.money[s] -= d.cost; b.q.push({ t, l: d.time, m: d.time }); if (T[t] && t !== 'drone' && S.res) S.res[s] -= T[t].pp || 1; return '';
  },
  cancel(S, s, t) { let best = null; for (const e of S.ents) if (e.s === s && T[e.t].b) { for (let i = e.q.length - 1; i >= 0; i--) if (e.q[i].t === t) { if (!best || i > best.i) best = { e, i }; break; } } if (!best) return; best.e.q.splice(best.i, 1); S.money[s] += def(t).cost; if (T[t] && t !== 'drone' && S.res) S.res[s] += T[t].pp || 1; },
  order(S, s, ids, k, x, y, tid) { // k : move, amove, attack, stop, harvest
    const us = ids.map(i => S.map.get(i)).filter(u => u && u.s === s && !T[u.t].b && u.hp > 0); if (!us.length) return;
    const tg = tid && S.map.get(tid);
    if (k === 'move' || k === 'amove') {
      const taken = { g: new Set(), a: new Set() }; let mx = 0, my = 0; for (const u of us) { mx += u.x / us.length; my += u.y / us.length; }
      us.sort((a, b) => (T[b.t].hp - T[a.t].hp) || hyp(a.x - x, a.y - y) - hyp(b.x - x, b.y - y));
      for (const u of us) {
        const c = T[u.t].cls, set = c === 'a' ? taken.a : taken.g; let p = us.length === 1 ? freeNear(S, x, y, c) : freeNear(S, x, y, c, set); if (!p) p = { x: u.x, y: u.y };
        set.add((p.y | 0) * S.N + (p.x | 0));
        u.o = { k: u.t === 'drone' || !T[u.t].w ? 'move' : k, x: p.x, y: p.y }; u.tg = 0; u.sk = 0; go(u, p.x, p.y);
      }
    } else for (const u of us) {
      u.tg = 0; halt(u);
      if (k === 'attack' && tg && canHit(u, tg)) u.o = { k: 'attack', id: tid };
      else if (k === 'attack' && tg) { u.o = { k: 'amove', x: tg.x, y: tg.y }; if (u.t === 'drone') u.o = { k: 'harvest' }; else go(u, tg.x, tg.y, 3); }
      else if (k === 'harvest' && u.t === 'drone') { u.o = { k: 'harvest' }; const i = (y | 0) * S.N + (x | 0); if (S.cr[i] > 1) u.o.c = i; }
      else if (k === 'harvest') { u.o = { k: 'amove', x, y }; go(u, x, y); }
      else { u.o = { k: 'idle' }; u.hx = u.x; u.hy = u.y; }
    }
  },
  rally(S, s, id, x, y) { const b = S.map.get(id); if (b && b.s === s) { b.rx = x; b.ry = y; } },
  repair(S, s, id) { const b = S.map.get(id); if (b && b.s === s && T[b.t].b) b.rep = !b.rep; },
  // démanteler ses propres unités : elles disparaissent et rendent la moitié de leur prix (au prorata de leur état)
  scrap(S, s, ids) { let v = 0; for (const id of ids) { const u = S.map.get(id); if (!u || u.s !== s || T[u.t].b || u.hp <= 0) continue; v += Math.round(T[u.t].cost * 0.5 * u.hp / u.mhp); u.hp = 0; u.scrap = 1; } S.money[s] += v; if (v) S.ev.push({ k: 'scrap', s, v }); return v; },
  sell(S, s, id) { const b = S.map.get(id); if (!b || b.s !== s || !T[b.t].b || b.sold) return; for (const q of b.q) S.money[s] += def(q.t).cost; S.money[s] += Math.round(T[b.t].cost * 0.5 * b.hp / b.mhp); b.sold = 1; b.hp = 0; S.ev.push({ k: 'sell', x: b.x, y: b.y, s }); },
  giveup(S, s) { if (!S.gu && !S.dead[s] && !S.over) S.gu = { s, t: S.t }; }, /* abandon : autodestruction de la base, bâtiment après bâtiment */
  ultReady: (S, s) => S.lv[s] >= 3 && !S.ult[s] && has(S, s, 'noyau'),
  ultFire(S, s, x, y) { // visable sur tout terrain déjà exploré ; tout le monde est averti
    if (!cmd.ultReady(S, s) || !S.exp[s][(y | 0) * S.N + (x | 0)]) return false;
    S.ult[s] = S.t; S.strikes.push({ s, x, y, at: S.t + ULT.delay }); S.ev.push({ k: 'ultwarn', s, x, y }); return true;
  },
  empReady: (S, s) => has(S, s, 'labo') && S.t >= S.emp[s],
  empFire(S, s, x, y) {
    if (!cmd.empReady(S, s) || !S.vis[s][(y | 0) * S.N + (x | 0)]) return false; S.emp[s] = S.t + 100;
    for (const e of S.ents) if (e.s !== s && hyp(e.x - x, e.y - y) < 4.2 + (T[e.t].size || 0) / 2) e.emp = S.t + (T[e.t].b ? 10 : 7);
    S.ev.push({ k: 'emp', s, x, y }); return true;
  },
};

/* ---------- un pas de simulation ---------- */
// Marée de lumen : par anneaux autour du centre de la carte, le rivage avance d'une case ou recule d'une case.
// La règle est symétrique, donc équitable ; si elle coupait une base du reste par voie de terre, seule la décrue est gardée.
function tide(S) {
  const N = S.N, c = (N - 1) / 2; let old = S.ter; const ter = old.slice(), nb = (i, v) => { const x = i % N, y = i / N | 0; return (x > 0 && old[i - 1] === v) || (x < N - 1 && old[i + 1] === v) || (y > 0 && old[i - N] === v) || (y < N - 1 && old[i + N] === v); };
  const keep = i => { const x = i % N + .5, y = (i / N | 0) + .5; return S.start.some(p => hyp(p.x - x, p.y - y) < 10) || S.fields.some(f => hyp(f.x - x, f.y - y) < 5); }, flood = [];
  for (let pass = 0; pass < 3; pass++, old = ter.slice()) for (let i = 0; i < N * N; i++) { const band = Math.floor(hyp(i % N - c, (i / N | 0) - c) / 7) & 1;
    if (band === 0 && old[i] === 0 && !S.occ[i] && !S.cr[i] && nb(i, 2) && !keep(i)) { ter[i] = 2; flood.push(i); } else if (band === 1 && old[i] === 2 && nb(i, 0)) ter[i] = 0; }
  const ok = () => { const seen = new Uint8Array(N * N), q = [(S.start[0].y | 0) * N + (S.start[0].x | 0)]; seen[q[0]] = 1; while (q.length) { const i = q.pop(), x = i % N; for (const j of [x > 0 ? i - 1 : -1, x < N - 1 ? i + 1 : -1, i - N, i + N]) if (j >= 0 && j < N * N && !seen[j] && (ter[j] === 0 || S.occ[j])) { seen[j] = 1; q.push(j); } } return S.start.every(p => seen[(p.y | 0) * N + (p.x | 0)]); };
  if (!ok()) for (const i of flood) ter[i] = 0;
  S.ter = ter;
  for (const u of S.ents) if (!T[u.t].b && T[u.t].cls === 'g' && ter[(u.y | 0) * N + (u.x | 0)] === 2) { const p = freeNear(S, u.x, u.y, 'g'); if (p) { u.x = p.x; u.y = p.y; } }
  for (const u of S.ents) if (u.path) { if (u.goal) u.want = { ...u.goal }; u.path = null; }
  S.ev.push({ k: 'tide' });
}
function step(S) {
  S.tick++; S.t += DT; const N = S.N, t = S.t;
  if (S.ev.length > 600) S.ev.splice(0, 300);
  if (S.tide > 0) { if (S.tick === Math.round((S.tide - 25) / DT)) S.ev.push({ k: 'tidewarn' }); if (t >= S.tide) { S.tide = -1; tide(S); } }
  // cases de voisinage
  const W = S.cw = Math.ceil(N / 4); if (!S.cells || S.cells.length !== W * W) S.cells = Array.from({ length: W * W }, () => []); for (const c of S.cells) c.length = 0;
  for (const e of S.ents) S.cells[clamp(e.y / 4 | 0, 0, W - 1) * W + clamp(e.x / 4 | 0, 0, W - 1)].push(e);
  if (S.tick % 5 === 0) vision(S);
  if (S.tick % 20 === 0) { S.pw = S.fac.map((_, s) => power(S, s)); for (const i of S.crl) if (S.cr[i] < S.crm[i]) S.cr[i] = Math.min(S.crm[i], S.cr[i] + 0.45); }
  for (let s = 0; s < S.n; s++) if (S.ai[s] && !S.dead[s] && t >= S.ai[s].next) { S.ai[s].next = t + LEVELS[S.ai[s].l].think; think(S, s); }

  for (const e of S.ents.slice()) { if (e.hp > 0) T[e.t].b ? stepB(S, e) : stepU(S, e); }
  // frappes ultimes : dégâts étalés sur quelques secondes, le Noyau n'en subit que 40 %
  for (let i = S.strikes.length - 1; i >= 0; i--) {
    const k = S.strikes[i]; if (t < k.at) continue; if (!k.go) { k.go = 1; S.ev.push({ k: 'ult', s: k.s, x: k.x, y: k.y }); }
    const U = FACTIONS[S.fac[k.s]].ult || {}, hot = t <= k.at + ULT.dur;
    if (S.tick % 5 === 0) for (const e of S.ents) if (e.s !== k.s) { const q = dist(k, e); if (q >= ULT.r) continue; const B = T[e.t].b;
      if (hot) hurt(S, e, (U.dmg || ULT.dmg) * (1 - 0.5 * q / ULT.r) * (e.t === 'noyau' ? U.core || 0.4 : B ? U.bld || 1 : U.unit || 1) * 5 * DT / ULT.dur, null, k.s);
      else if (e.t !== 'noyau') hurt(S, e, (B ? 45 : 70) * 5 * DT, null, k.s); /* incendie des Crazy */ }
    if (!hot && U.stun && !k.st) { k.st = 1; for (const e of S.ents) if (e.s !== k.s && e.hp > 0 && dist(k, e) < ULT.r * 1.4) e.emp = Math.max(e.emp || 0, t + (e.t === 'noyau' ? 4 : U.stun)); S.ev.push({ k: 'emp', s: k.s, x: k.x, y: k.y }); }
    if (t > k.at + ULT.dur + (U.burn || 0)) S.strikes.splice(i, 1);
  }
  // projectiles
  for (let i = S.proj.length - 1; i >= 0; i--) {
    const p = S.proj[i]; if (t < p.at) continue; S.proj.splice(i, 1); const by = S.map.get(p.id);
    if (p.tg) { const e = S.map.get(p.tg); if (e) { hurt(S, e, p.d, by, p.s); S.ev.push({ k: 'boom', x: e.x, y: e.y, r: 0.5, a: T[e.t].arm === 'air' ? 1 : 0, s: p.s }); } }
    else { for (const e of S.ents) if (e.s !== p.s && T[e.t].arm !== 'air') { const q = dist(p, e); if (q < p.r) hurt(S, e, p.d * MULT.pla[T[e.t].arm] * (1 - 0.5 * q / p.r), by, p.s); } S.ev.push({ k: 'boom', x: p.x, y: p.y, r: p.r, s: p.s }); }
  }
  // calcul des chemins, avec un budget par pas
  let budget = 14; const L = S.ents.length;
  for (let j = 0; j < L && budget; j++) { const u = S.ents[(j + S.tick * 7) % L]; if (!u.want) continue; budget--; const w = u.want, c = T[u.t].cls; u.want = null; const g = w.r ? w : (freeNear(S, w.x, w.y, c) || w); u.goal = { x: w.r ? w.x : g.x, y: w.r ? w.y : g.y, r: w.r }; u.path = findPath(S, u.x, u.y, g.x, g.y, w.r, c); u.pi = 0; if (!u.path.length) u.path = null; }
  separate(S);
  // mort subite : quand plus aucun camp n'a de réserve, il reste 3 minutes ; ensuite le camp le plus fort (bâtiments et unités restants) l'emporte
  if (S.res && !S.over && S.tick % 40 === 0) { const live = S.fac.map((_, i) => i).filter(i => !S.dead[i]);
    if (live.length > 1 && (t > 3000 || live.every(i => S.res[i] < 1))) { /* réserves vides, ou 50 minutes de jeu : mort subite */ if (!S.sd) { S.sd = t + 180; S.ev.push({ k: 'sdwarn' }); } else if (t >= S.sd) { const sc = i => S.ents.reduce((a, e) => a + (e.s === i ? e.hp : 0), 0); live.sort((a, b) => sc(b) - sc(a)); S.over = { win: live[0], t, sd: 1 }; S.ev.push({ k: 'over' }); } } }
  // morts
  if (S.gu && !S.over && t >= S.gu.t) { const g = S.gu, mine = S.ents.filter(e => e.s === g.s && e.hp > 0 && T[e.t].b), b = mine.find(e => e.t !== 'noyau') || mine[0];
    if (!b) { for (const e of S.ents) if (e.s === g.s) e.hp = 0; S.gu = null; }
    else { const core = b.t === 'noyau', r = core ? 7 : (T[b.t].size || 1) / 2 + 2.6; for (const e of S.ents) if (e.s !== g.s) { const q = dist(b, e); if (q < r) hurt(S, e, (core ? 900 : 260) * (1 - 0.5 * q / r) * (T[e.t].b ? 0.5 : 1), null, g.s); }
      S.ev.push({ k: 'boom', x: b.x, y: b.y, r: r * 0.8, s: g.s, big: 1 }); if (core) S.ev.push({ k: 'ult', s: g.s, x: b.x, y: b.y }); b.hp = 0; g.t = t + (core ? 0.1 : 0.35); if (core) for (const e of S.ents) if (e.s === g.s) e.hp = 0; } }
  if (S.ents.some(e => e.hp <= 0)) {
    for (const e of S.ents) if (e.hp <= 0) { S.map.delete(e.id); if (T[e.t].b) stamp(S, e, 0); }
    S.ents = S.ents.filter(e => e.hp > 0); S.pw = S.fac.map((_, s) => power(S, s));
    if (!S.over) for (let s = 0; s < S.n; s++) if (!S.dead[s] && !S.ents.some(e => e.s === s && T[e.t].b && e.t !== 'tourelle' && e.t !== 'reacteur')) {
      S.dead[s] = t; S.ev.push({ k: 'elim', s });
      for (const e of S.ents) if (e.s === s) { e.hp = 0; S.map.delete(e.id); if (T[e.t].b) stamp(S, e, 0); S.ev.push({ k: 'die', t: e.t, s, x: e.x, y: e.y, b: !!T[e.t].b, z: T[e.t].size || T[e.t].r * 2 }); }
      S.ents = S.ents.filter(e => e.s !== s);
      const alive = S.dead.map((d, i) => d ? -1 : i).filter(i => i >= 0);
      if (alive.length === 1 || (s === 0 && !S.auto[0])) { S.over = { win: alive.length === 1 ? alive[0] : -1, t }; S.ev.push({ k: 'over' }); break; }
    }
  }
}
function stepB(S, b) {
  const d = T[b.t], t = S.t;
  if (b.prog < 1) { b.prog = Math.min(1, b.prog + DT / d.time); b.hp = Math.min(b.mhp, b.hp + b.mhp * 0.9 * DT / d.time); if (b.prog >= 1) { S.pw[b.s] = power(S, b.s); S.ev.push({ k: 'built', s: b.s, t: b.t, x: b.x, y: b.y }); if (b.t === 'raffinerie') { const u = spawn(S, b.s, 'drone', b.x, b.y + 2); u.o = { k: 'harvest' }; } } return; }
  if (b.rep) { if (b.hp >= b.mhp || S.money[b.s] < 1) b.rep = false; else { b.hp = Math.min(b.mhp, b.hp + 30 * DT); S.money[b.s] -= 5 * DT; } }
  if (b.emp > t) return;
  if (b.q.length) {
    const q = b.q[0]; q.l -= DT * (S.pw[b.s].low ? 0.5 : 1) * (FACTIONS[S.fac[b.s]].mk || 1);
    if (q.l <= 0) {
      b.q.shift();
      if (CORE[q.t]) { S.lv[b.s] = q.t === 'noyau2' ? 2 : 3; b.mhp += 800; b.hp += 800; S.pw[b.s] = power(S, b.s); S.ev.push({ k: 'level', s: b.s, l: S.lv[b.s], x: b.x, y: b.y }); }
      else if (RESEARCH[q.t]) { S.up[b.s][q.t] = 1; S.ev.push({ k: 'tech', s: b.s, t: q.t }); }
      else {
        const rx = b.rx ?? b.x + (S.N / 2 - b.x) * 0.08, ry = b.ry ?? b.y + d.size / 2 + 1.5, a = Math.atan2(ry - b.y, rx - b.x);
        const u = spawn(S, b.s, q.t, b.x + Math.cos(a) * (d.size / 2 + 0.7), b.y + Math.sin(a) * (d.size / 2 + 0.7)); u.a = a; S.st[b.s].made++;
        if (q.t === 'drone' && b.rx === undefined) u.o = { k: 'harvest' }; else cmd.order(S, b.s, [u.id], q.t === 'drone' && S.crm[(ry | 0) * S.N + (rx | 0)] ? 'harvest' : 'amove', rx, ry);
        S.ev.push({ k: 'ready', s: b.s, t: q.t, x: u.x, y: u.y });
      }
    }
  }
  if (d.w) { b.cd -= DT; let e = b.tg && S.map.get(b.tg); if (!e || e.hp <= 0 || dist(b, e) > d.range || !canHit(b, e) || (S.tick + b.id) % 20 === 0) { if ((S.tick + b.id) % 6 === 0) { e = acquire(S, b, d.range); b.tg = e ? e.id : 0; } else e = null; } if (e) engage(S, b, e, false); }
  // soins gratuits à proximité
  if ((b.t === 'caserne' || b.t === 'usine') && (S.tick + b.id) % 10 === 0) for (const u of S.ents) if (u.s === b.s && !T[u.t].b && u.hp < u.mhp && (T[u.t].arm === 'inf') === (b.t === 'caserne') && t - u.lh > 3 && hyp(u.x - b.x, u.y - b.y) < 5) u.hp = Math.min(u.mhp, u.hp + u.mhp * 0.02);
}
function stepU(S, u) {
  const d = T[u.t], t = S.t, o = u.o; u.px = u.x; u.py = u.y; if (u.emp > t) return; if (u.cd > 0) u.cd -= DT;
  if (u.kl >= 3 && t - u.lh > 5 && u.hp < u.mhp) u.hp = Math.min(u.mhp, u.hp + u.mhp * 0.01 * DT);
  if (d.regen && t - u.lh > 4 && u.hp < u.mhp) u.hp = Math.min(u.mhp, u.hp + u.mhp * d.regen * DT);
  if (d.uniq) { // l'Explorateur pirate un bâtiment ennemi affaibli (sous 35 %, hors Noyau) s'il reste 5 s à côté : le bâtiment change de camp
    let tg = null; for (const e of S.ents) { const de = T[e.t]; if (de.b && e.s !== u.s && e.hp > 0 && e.prog >= 1 && e.t !== 'noyau' && e.hp < e.mhp * .35 && Math.abs(e.x - u.x) < de.size / 2 + 1.6 && Math.abs(e.y - u.y) < de.size / 2 + 1.6) { tg = e; break; } }
    if (!tg) u.cap = 0; else { u.cap = (u.cap || 0) + DT; if ((S.tick & 3) === 0) S.ev.push({ k: 'hack', s: u.s, x: u.x, y: u.y, x2: tg.x, y2: tg.y, a2: 0, p: u.cap / 5 });
      if (u.cap >= 5) { const old = tg.s; u.cap = 0; S.st[old].lost++; S.st[u.s].kill++; tg.s = u.s; tg.q = []; tg.tg = 0; tg.hp = Math.max(tg.hp, tg.mhp * .5); S.pw[old] = power(S, old); S.pw[u.s] = power(S, u.s); S.ev.push({ k: 'built', s: u.s, t: tg.t, x: tg.x, y: tg.y, cap: 1 }); } } }
  if (o.k === 'harvest') harvest(S, u);
  else if (d.w) {
    let e = u.tg && S.map.get(u.tg); if (e && (!canHit(u, e) || !sees(S, u.s, e))) e = null;
    const look = (S.tick + u.id) % 8 === 0;
    if (o.k === 'attack') {
      const g = S.map.get(o.id);
      if (!g || !canHit(u, g)) { u.o = { k: 'idle' }; u.hx = u.x; u.hy = u.y; u.tg = 0; halt(u); }
      else if (sees(S, u.s, g)) { o.x = g.x; o.y = g.y; u.tg = g.id; engage(S, u, g, true); }
      else if (o.x === undefined || (!u.path && !u.want)) { if (o.x !== undefined && hyp(u.x - o.x, u.y - o.y) < 3) { u.o = { k: 'idle' }; u.hx = u.x; u.hy = u.y; } else { o.x = g.x; o.y = g.y; go(u, g.x, g.y, 2); } }
    } else if (o.k === 'move') {
      if (d.run) { if (look || !e) e = look ? acquire(S, u, d.range) : null; u.tg = e ? e.id : 0; if (e) engage(S, u, e, false); }
      if (!u.path && !u.want) { u.o = { k: 'idle' }; u.hx = u.x; u.hy = u.y; }
    } else { // attente ou assaut
      if (look) {
        let n = acquire(S, u, Math.max(d.range, d.sight));
        if (!n && o.k === 'idle' && t - u.lh < 1 && u.lb) { const a = S.map.get(u.lb); if (a && canHit(u, a) && sees(S, u.s, a)) n = a; }
        if (n && o.k === 'idle' && hyp(n.x - u.hx, n.y - u.hy) > d.sight + 3 + (T[n.t].size || 0)) n = null; e = n; u.tg = n ? n.id : 0;
      }
      if (e) engage(S, u, e, true);
      else if (!u.path && !u.want) {
        if (o.k === 'amove') { if (hyp(u.x - o.x, u.y - o.y) < 1.2 || (u.sk || 0) > 3) { u.o = { k: 'idle' }; u.hx = u.x; u.hy = u.y; u.sk = 0; } else { u.sk = (u.sk || 0) + 0.34; go(u, o.x, o.y); } }
        else if (hyp(u.x - u.hx, u.y - u.hy) > 2) { if ((u.sk || 0) > 3) { u.hx = u.x; u.hy = u.y; u.sk = 0; } else { u.sk = (u.sk || 0) + 1; go(u, u.hx, u.hy); } }
      }
    }
  } else if (o.k === 'move' && !u.path && !u.want) { u.o = { k: 'idle' }; u.hx = u.x; u.hy = u.y; }
  // déplacement
  if (u.path) {
    let left = d.sp * FACTIONS[S.fac[u.s]].sp * DT; const p = u.path[u.pi], dx = p.x - u.x, dy = p.y - u.y, L = hyp(dx, dy), last = u.pi === u.path.length - 1;
    if (L < (last ? 0.12 : 0.35) || L < left) { if (last) { if (pass(S, p.x | 0, p.y | 0, d.cls) && L < left) { u.x = p.x; u.y = p.y; } u.path = null; } else u.pi++; }
    else {
      const an = Math.atan2(dy, dx); u.a = turnTo(u.a, an, d.arm === 'inf' ? 0.5 : 0.22); if (!u.tg) u.ta = turnTo(u.ta, an, 0.2);
      let diff = Math.abs(Math.atan2(Math.sin(an - u.a), Math.cos(an - u.a))); if (diff > 1) left *= 0.35;
      const nx = u.x + dx / L * left, ny = u.y + dy / L * left;
      if (d.cls === 'a' || pass(S, nx | 0, ny | 0, d.cls) || !pass(S, u.x | 0, u.y | 0, d.cls)) { u.x = nx; u.y = ny; } else if (pass(S, nx | 0, u.y | 0, d.cls)) u.x = nx; else if (pass(S, u.x | 0, ny | 0, d.cls)) u.y = ny;
    }
    if ((S.tick + u.id) % 20 === 0) { // bloqué ?
      if (u.path && hyp(u.x - (u.ox ?? -9), u.y - (u.oy ?? -9)) < d.sp * 0.15) { u.sk = (u.sk || 0) + 1; if (u.sk > 3 && u.o.k !== 'harvest' && u.goal && hyp(u.x - u.goal.x, u.y - u.goal.y) < 4) { halt(u); if (u.o.k === 'move' || u.o.k === 'amove') { u.o = { k: 'idle' }; u.hx = u.x; u.hy = u.y; } u.sk = 0; } else if (u.goal) u.want = { ...u.goal }; }
      else if (u.sk) u.sk = 0; u.ox = u.x; u.oy = u.y;
    }
  }
}
function separate(S) { // les unités ne se superposent pas (sauf les drones entre eux)
  const W = S.cw;
  const push = (u, x, y) => { const c = T[u.t].cls; if (u.emp > S.t) return; if (pass(S, u.x + x | 0, u.y | 0, c)) u.x += x; if (pass(S, u.x | 0, u.y + y | 0, c)) u.y += y; };
  for (let cy = 0; cy < W; cy++) for (let cx = 0; cx < W; cx++) for (const a of S.cells[cy * W + cx]) {
    const A = T[a.t]; if (A.b || a.hp <= 0) continue;
    for (let y = cy; y <= Math.min(W - 1, cy + 1); y++) for (let x = Math.max(0, cx - 1); x <= Math.min(W - 1, cx + 1); x++) { if (y === cy && x < cx) continue; for (const b of S.cells[y * W + x]) {
      const B = T[b.t]; if (B.b || b.hp <= 0 || a === b || (y === cy && x === cx && b.id < a.id) || (A.cls === 'a') !== (B.cls === 'a')) continue;
      if (a.o.k === 'harvest' || b.o.k === 'harvest') continue;
      let dx = b.x - a.x, dy = b.y - a.y, R = A.r + B.r, q = dx * dx + dy * dy; if (q >= R * R) continue;
      let L = Math.sqrt(q); if (L < 0.01) { dx = Math.cos(a.id); dy = Math.sin(a.id); L = 1; } const m = (R - Math.sqrt(q)) * 0.4 / L, ka = B.r * B.r / (A.r * A.r + B.r * B.r);
      push(a, -dx * m * ka, -dy * m * ka); push(b, dx * m * (1 - ka), dy * m * (1 - ka));
    } }
  }
  for (const u of S.ents) if (!T[u.t].b) { u.x = clamp(u.x, 0.3, S.N - 0.3); u.y = clamp(u.y, 0.3, S.N - 0.3); }
}

/* ---------- adversaire ---------- */
function spot(S, s, t, ox, oy, rmax, margin) { // meilleur emplacement libre près d'un point
  const z = T[t].size; let best = null, bd = 1e9;
  for (let y = -rmax; y <= rmax; y++) for (let x = -rmax; x <= rmax; x++) { const d = hyp(x, y) + rnd(S) * 0.8; if (d >= bd) continue; const tx = Math.round(ox + x - z / 2), ty = Math.round(oy + y - z / 2); if (!canPlace(S, s, t, tx, ty, margin)) { bd = d; best = { tx, ty }; } }
  return best;
}
function think(S, s) {
  const A = S.ai[s], L = LEVELS[A.l], t = S.t, me = S.start[s], FA = FACTIONS[S.fac[s]], [U1, , U3] = FA.troops, MO = FA.moto;
  if (A.foe === undefined || S.dead[A.foe]) A.foe = S.fac.map((_, i) => i).filter(i => i !== s && !S.dead[i]).map(i => ({ i, d: hyp(S.start[i].x - me.x, S.start[i].y - me.y) * (0.6 + rnd(S)) })).sort((a, b) => a.d - b.d)[0].i;
  const foe = S.start[A.foe], n = {}, mine = [], blds = [];
  let up = 0;
  for (const e of S.ents) {
    if (e.s === s) { n[e.t] = (n[e.t] || 0) + 1; if (T[e.t].b) { blds.push(e); if (e.prog < 1) { n.wip = (n.wip || 0) + 1; up += T[e.t].pw; } for (const q of e.q) n[q.t] = (n[q.t] || 0) + 1; } else if (T[e.t].w) mine.push(e); }
    else if (sees(S, s, e)) { A.seen[e.id] = { t: e.t, at: t }; if (T[e.t].b) A.seenB[e.id] = { x: e.x, y: e.y, t: e.t, s: e.s }; }
  }
  const c = k => n[k] || 0; let m = S.money[s];
  for (const id in A.seenB) { const b = A.seenB[id]; if (S.vis[s][(b.y | 0) * S.N + (b.x | 0)] && !S.map.get(+id)) delete A.seenB[id]; else if (S.dead[b.s]) delete A.seenB[id]; }
  for (const id in A.seen) if (t - A.seen[id].at > 90 || !S.map.get(+id)) delete A.seen[id];

  /* économie et construction */
  let want = null; const pw = S.pw[s], margin = pw.p - pw.c + up;
  const home = S.crl.reduce((a, i) => a + (hyp(i % S.N - me.x, (i / S.N | 0) - me.y) < 15 ? S.cr[i] : 0), 0);
  const refs = blds.filter(b => b.t === 'raffinerie');
  if (!c('noyau')) want = m > 2000 ? 'noyau' : null;
  if (!want) {
    if (!c('reacteur')) want = 'reacteur';
    else if (!refs.length) want = 'raffinerie';
    else if (margin < 12) want = 'reacteur';
    else if (!c('caserne')) want = 'caserne';
    else if (!c('usine')) want = 'usine';
    else if (c('tourelle') < 1 && t > 200) want = 'tourelle';
    else if (refs.length < (A.l === 'facile' ? 2 : 3) && (t > 280 + refs.length * 200 || home < 2500)) want = 'raffinerie';
    else if (!c('labo') && t > (A.l === 'facile' ? 600 : 330)) want = 'labo';
    else if (c('tourelle') < Math.min(L.tur, 1 + t / 150)) want = 'tourelle';
    else if (m > 1600 && c('usine') < 2 && A.l !== 'facile') want = 'usine';
    else if (m > 1600 && c('caserne') < 2) want = 'caserne';
  }
  let reserve = 0;
  if (want && (c('wip') < 2 || want === 'reacteur')) {
    if (m >= T[want].cost && !cmd.whyNot(S, s, want)) {
      let p = null;
      if (want === 'raffinerie') {
        const fs = S.fields.map(f => { let a = 0; for (const i of S.crl) if (hyp(i % S.N - f.x, (i / S.N | 0) - f.y) < 5) a += S.cr[i]; const near = refs.some(r => hyp(r.x - f.x, r.y - f.y) < 8); return { f, sc: hyp(f.x - me.x, f.y - me.y) + (near ? 1e3 : 0) + (a < 1500 ? 500 : 0) + (hyp(f.x - foe.x, f.y - foe.y) < 18 ? 300 : 0) }; }).sort((a, b) => a.sc - b.sc);
        for (const q of fs.slice(0, 3)) { if (q.sc > 250) break; p = spot(S, s, want, q.f.x, q.f.y, 6, 0); if (p) break; }
        if (!p) { A.norf = t; }
      } else if (want === 'tourelle') { const b = refs.length && rnd(S) < 0.5 ? refs[rnd(S) * refs.length | 0] : { x: me.x, y: me.y }, a = Math.atan2(foe.y - b.y, foe.x - b.x) + (rnd(S) - 0.5) * 1.4; p = spot(S, s, want, b.x + Math.cos(a) * 5, b.y + Math.sin(a) * 5, 4, 0); }
      else p = spot(S, s, want, me.x, me.y, 11, 1) || spot(S, s, want, me.x, me.y, 11, 0);
      if (p && !cmd.place(S, s, want, p.tx, p.ty)) m = S.money[s];
    } else if (!cmd.whyNot(S, s, want).startsWith('Requiert')) reserve = T[want].cost;
  }
  for (const b of blds) if (b.prog >= 1 && !b.rep && b.hp < b.mhp * 0.75 && m > 150) b.rep = true;
  const dr = c('drone'); if (dr < Math.min(L.drones, 1 + refs.length * 3) && m >= 400 && !blds.some(b => b.t === 'noyau' && b.q.length)) { cmd.train(S, s, 'drone'); m = S.money[s]; }
  if (c('labo') && A.l !== 'facile' && m > 1100) for (const r of ['surtension', 'blindage', 'soutes']) if (!cmd.train(S, s, r)) { m = S.money[s]; break; }

  /* niveaux du Noyau et ultime */
  if (t > L.core && c('labo') && S.lv[s] < 3) { const k = S.lv[s] < 2 ? 'noyau2' : 'noyau3'; const y = cmd.whyNot(S, s, k); if (!y) { cmd.train(S, s, k); m = S.money[s]; } else if (y === 'Lumen insuffisant') reserve = Math.max(reserve, CORE[k].cost * 0.8); }
  if (cmd.ultReady(S, s)) { let b = null, bv = 0; const K = Object.values(A.seenB); for (const q of K) { let v = 0; for (const p of K) if (p.s === q.s && hyp(p.x - q.x, p.y - q.y) < 5) v += p.t === 'noyau' ? 700 : T[p.t].cost; if (v > bv) { bv = v; b = q; } } if (b && bv >= 2200) cmd.ultFire(S, s, b.x, b.y); }

  /* troupes : composition adaptée à ce qui a été aperçu */
  let val = 0; for (const u of mine) val += T[u.t].cost;
  let inf = 1, veh = 1, air = 0; for (const id in A.seen) { const q = T[A.seen[id].t]; if (!q.b && q.w) { if (q.arm === 'inf') inf += q.cost; if (q.arm === 'veh') veh += q.cost; if (q.arm === 'air') air += q.cost; } }
  const tot = inf + veh + air; if (reserve && val < 500 + t * 0.8) reserve *= val < 250 ? 0 : 0.5;
  const pick = list => { let b = null, bs = 0; for (const [k, w] of list) { const y = cmd.whyNot(S, s, k); if (y && y !== 'Lumen insuffisant') continue; const sc = w * (0.5 + rnd(S)); if (sc > bs) { bs = sc; b = k; } } return b; };
  for (const b of blds) {
    if (b.prog < 1 || b.q.length > 1) continue; let k = null;
    if (b.t === 'caserne') k = pick([[U1, 0.8 + inf / tot + (T[U1].air ? 2 : 0) * air / tot], ['percerail', 0.5 + 1.6 * veh / tot + (T[U1].air ? 0.6 : 2.4) * air / tot], [U3, U3 === 'pirate' ? (c(U3) < 2 ? 0.7 * veh / tot : 0) : c(U3) < 8 ? 0.9 : 0.3]]);
    if (b.t === 'usine') k = pick([[MO, c(MO) < 5 ? 0.6 + 0.5 * inf / tot : 0.1], ['char', 1.1], ['frelon', t > 260 ? 0.6 : 0], ['mortier', c('mortier') < 3 ? 0.7 : 0]]);
    if (k && m - reserve >= T[k].cost && !cmd.train(S, s, k)) m = S.money[s];
  }

  /* éclaireur : découvre les gisements */
  if (t > 60 && m - reserve >= 700 && !cmd.whyNot(S, s, 'explo')) { cmd.train(S, s, 'explo'); m = S.money[s]; }
  let sc = mine.find(u => u.g === 9); const hid = S.fields.filter(f => !S.exp[s][(f.y | 0) * S.N + (f.x | 0)] && hyp(f.x - foe.x, f.y - foe.y) > 14).sort((a, b) => hyp(a.x - me.x, a.y - me.y) - hyp(b.x - me.x, b.y - me.y));
  if (!sc && hid.length && t > 25) { sc = mine.find(u => u.t === 'explo' && !u.g) || mine.find(u => u.t === MO && !u.g) || mine.find(u => u.t === U1 && !u.g); if (sc) { sc.g = 9; sc.o = { k: 'idle' }; } }
  if (sc) { if (!hid.length) { sc.g = 0; cmd.order(S, s, [sc.id], 'move', me.x, me.y); } else if (sc.o.k === 'idle') cmd.order(S, s, [sc.id], 'move', hid[0].x, hid[0].y); }

  /* défense */
  let alert = null; for (const e of S.ents) if (e.s === s && (T[e.t].b || e.t === 'drone') && t - e.lh < 3 && e.lx !== undefined) { alert = e; if (T[e.t].b) break; }
  const pool = mine.filter(u => !u.g), atk = mine.filter(u => u.g === 1);
  if (alert) { const ids = pool.filter(u => u.o.k === 'idle' && !u.tg).map(u => u.id); if (ids.length) cmd.order(S, s, ids, 'amove', alert.lx, alert.ly); if (T[alert.t].b && A.l !== 'facile') { let th = 0; for (const e of S.ents) if (e.s !== s && T[e.t].w && !T[e.t].b && hyp(e.x - alert.x, e.y - alert.y) < 10) th += T[e.t].cost; const back = th > 500 ? atk.filter(u => !u.tg) : []; for (const u of back) u.g = 0; if (back.length) cmd.order(S, s, back.map(u => u.id), 'amove', alert.lx, alert.ly); } }
  else { const a = Math.atan2(foe.y - me.y, foe.x - me.x), gx = me.x + Math.cos(a) * 6, gy = me.y + Math.sin(a) * 6; const ids = pool.filter(u => u.o.k === 'idle' && !u.tg && hyp(u.x - gx, u.y - gy) > 8).map(u => u.id); if (ids.length) cmd.order(S, s, ids, 'amove', gx, gy); }

  /* offensive par vagues */
  const target = from => { let b = null, bd = 1e9; for (const id in A.seenB) { const q = A.seenB[id]; if (q.s !== A.foe) continue; const d = hyp(q.x - from.x, q.y - from.y) + (q.t === 'tourelle' ? 6 : 0); if (d < bd) { bd = d; b = q; } } if (b) return b; if (!S.vis[s][(foe.y | 0) * S.N + (foe.x | 0)] && !A.razed[A.foe]) return foe; A.razed[A.foe] = 1; const f = S.fields[rnd(S) * S.fields.length | 0]; return { x: clamp(f.x + (rnd(S) - 0.5) * 16, 2, S.N - 3), y: clamp(f.y + (rnd(S) - 0.5) * 16, 2, S.N - 3) }; };
  const pv = pool.reduce((a, u) => a + T[u.t].cost, 0), av = atk.reduce((a, u) => a + T[u.t].cost, 0);
  const big = 1 + (S.n - 2) * BIG, need = Math.min(6500, (L.base + A.wave * L.grow) * big), full = pop(S, s) >= CAP - 5 || (S.res && S.res[s] < 3); // plafond atteint ou réserve à sec : l'ordinateur lance tout ce qu'il a
  if (!alert && t > L.first * big && (pv >= need || full) && !(atk.length && av > A.gv * 0.6 && pv < need)) { for (const u of pool) u.g = 1; const all = pool.concat(atk); A.gv = pv + av; A.wave++; if (S.n > 2) { // réputation : si un camp domine nettement, les autres se liguent contre lui ; sinon cible au hasard comme avant
      const pw = S.fac.map(() => 0); for (const e of S.ents) if (e.hp > 0) pw[e.s] += T[e.t].cost || 0; let top = -1; for (let i = 0; i < S.n; i++) if (!S.dead[i] && (top < 0 || pw[i] > pw[top])) top = i;
      const rest = pw.filter((_, i) => i !== top && !S.dead[i]), avg = rest.reduce((x, y) => x + y, 0) / Math.max(1, rest.length);
      if (top !== s && rest.length > 1 && pw[top] > avg * 1.35) { if (A.foe !== top) S.ev.push({ k: 'pact', s, v: top }); A.foe = top; } else if (rnd(S) < 0.5) A.foe = undefined; } const g = A.foe === undefined ? foe : target(me); cmd.order(S, s, all.map(u => u.id), 'amove', g.x, g.y); S.ev.push({ k: 'wave', s }); }
  else if (atk.length) {
    if (av < A.gv * 0.3 && Object.keys(A.seenB).length > 2 && A.l !== 'facile') { for (const u of atk) u.g = 0; cmd.order(S, s, atk.map(u => u.id), 'move', me.x, me.y); }
    else { const idle = atk.filter(u => u.o.k === 'idle' && !u.tg); if (idle.length) { const g = target(idle[0]); cmd.order(S, s, idle.map(u => u.id), 'amove', g.x, g.y); } }
  }
  // raid de motos sur l'économie adverse
  if (A.l !== 'facile' && t > 240 && t > (A.raid || 0)) { const mo = pool.filter(u => u.t === MO); if (mo.length >= 3) { A.raid = t + 150; const f = S.fields[A.foe ?? s]; for (const u of mo) u.g = 1; cmd.order(S, s, mo.map(u => u.id), 'amove', f.x, f.y); } }
  // impulsion IEM sur un groupe serré
  if (cmd.empReady(S, s) && A.l !== 'facile') for (const e of S.ents) if (e.s !== s && sees(S, s, e) && (T[e.t].w)) { let k = 0; for (const f of S.ents) if (f.s !== s && T[f.t].w && hyp(f.x - e.x, f.y - e.y) < 4) k += T[f.t].cost; if (k >= 1100 && mine.some(u => hyp(u.x - e.x, u.y - e.y) < 9)) { cmd.empFire(S, s, e.x, e.y); break; } }
}

root.Sim = { RES, CORE, ULT, SIZE, def, T, BUILD, RESEARCH, FACTIONS, LEVELS, CAP, DT, create, step, save, load, cmd, canPlace, pop, has, sees, hyp, clamp, pass };
})(typeof window !== 'undefined' ? window : globalThis);
