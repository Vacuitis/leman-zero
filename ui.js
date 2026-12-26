// Léman Zéro : menus, commandes tactiles et souris, boucle de jeu, sauvegarde, sons.
{
'use strict';
const Z = window.Sim, V = window.View, T = Z.T, DT = Z.DT;
const $ = id => document.getElementById(id);
const KEY = 'lemanzero.save.v3', OPT = 'lemanzero.options';
const store = { get(k) { try { return localStorage.getItem(k); } catch (e) { return null; } }, set(k, v) { try { localStorage.setItem(k, v); } catch (e) { } }, del(k) { try { localStorage.removeItem(k); } catch (e) { } } };

let S = null, demo = true, paused = false, acc = 0, last = 0, now = 0, icons = {}, iconFac = '';
const ui = { sel: new Set(), ghost: null, aim: null, box: null, retreat: false, tab: 'build', boxMode: false, info: '' };
const opt = Object.assign({ n: 1, lvl: 'facile', fac: 'crazy', sound: true, hints: true, quality: 1, style3: 'edge' }, JSON.parse(store.get(OPT) || '{}')); if (!Z.FACTIONS[opt.fac]) opt.fac = 'crazy';
const ME = 0;

/* ---------- sons synthétiques ---------- */
let AC = null, lastShot = 0;
function audio() { if (!AC) { try { AC = new (window.AudioContext || window.webkitAudioContext)(); } catch (e) { } } else if (AC.state === 'suspended') AC.resume(); }
function tone(f0, f1, dur, type, vol, delay) { const t = AC.currentTime + (delay || 0), o = AC.createOscillator(), g = AC.createGain(); o.type = type; o.frequency.setValueAtTime(f0, t); o.frequency.exponentialRampToValueAtTime(Math.max(20, f1), t + dur); g.gain.setValueAtTime(vol, t); g.gain.exponentialRampToValueAtTime(.001, t + dur); o.connect(g).connect(AC.destination); o.start(t); o.stop(t + dur + .02); }
function noise(dur, vol, freq) { const n = AC.sampleRate * dur | 0, b = AC.createBuffer(1, n, AC.sampleRate), d = b.getChannelData(0); for (let i = 0; i < n; i++) d[i] = (Math.random() * 2 - 1) * (1 - i / n) ** 2; const s = AC.createBufferSource(), g = AC.createGain(), f = AC.createBiquadFilter(); f.type = 'lowpass'; f.frequency.value = freq; s.buffer = b; g.gain.value = vol; s.connect(f).connect(g).connect(AC.destination); s.start(); }
/* ---------- musique générée par le code : aucune piste enregistrée, tout est calculé note par note ----------
   Quatre accords en la mineur tournent en boucle. Une nappe tient toujours ; la basse, l'arpège puis la batterie
   entrent à mesure que le combat chauffe (heat monte à chaque tir entendu et retombe en quelques secondes). */
const MU = { on: false, heat: 0, lvl: 0, step: 0, next: 0, timer: 0, out: null, nz: null, last: 0 };
const CHORDS = [[57, 60, 64, 69], [53, 57, 60, 65], [48, 55, 60, 64], [55, 59, 62, 67]], hz = m => 440 * 2 ** ((m - 69) / 12);
function musicInit() { const c = AC.createDynamicsCompressor(); c.threshold.value = -18; c.ratio.value = 4; MU.out = AC.createGain(); MU.out.gain.value = 0; MU.fx = AC.createDelay(1); MU.fx.delayTime.value = .47; const fb = AC.createGain(); fb.gain.value = .32; MU.fx.connect(fb).connect(MU.fx); MU.fx.connect(MU.out); MU.out.connect(c).connect(AC.destination);
  const n = AC.sampleRate, b = AC.createBuffer(1, n, n), d = b.getChannelData(0); for (let i = 0; i < n; i++) d[i] = Math.random() * 2 - 1; MU.nz = b; }
function mNote(f, t, dur, type, vol, cut, att, echo) { const o = AC.createOscillator(), g = AC.createGain(), fl = AC.createBiquadFilter(); o.type = type; o.frequency.value = f; fl.type = 'lowpass'; fl.frequency.setValueAtTime(cut, t); fl.Q.value = 2; g.gain.setValueAtTime(.0001, t); g.gain.linearRampToValueAtTime(vol, t + att); g.gain.exponentialRampToValueAtTime(.0001, t + dur); o.connect(fl).connect(g); g.connect(MU.out); if (echo) g.connect(MU.fx); o.start(t); o.stop(t + dur + .05); }
function mHit(t, dur, vol, type, freq) { const s = AC.createBufferSource(), g = AC.createGain(), f = AC.createBiquadFilter(); s.buffer = MU.nz; f.type = type; f.frequency.value = freq; g.gain.setValueAtTime(vol, t); g.gain.exponentialRampToValueAtTime(.0001, t + dur); s.connect(f).connect(g).connect(MU.out); s.start(t, Math.random() * .5, dur + .02); }
function mKick(t, vol) { const o = AC.createOscillator(), g = AC.createGain(); o.frequency.setValueAtTime(130, t); o.frequency.exponentialRampToValueAtTime(42, t + .14); g.gain.setValueAtTime(vol, t); g.gain.exponentialRampToValueAtTime(.0001, t + .26); o.connect(g).connect(MU.out); o.start(t); o.stop(t + .3); }
function musicTick() {
  if (!AC || AC.state !== 'running') return; if (!MU.out) musicInit();
  if (!MU.rain) { const sr = AC.createBufferSource(), hp = AC.createBiquadFilter(), lp = AC.createBiquadFilter(); sr.buffer = MU.nz; sr.loop = true; hp.type = 'highpass'; hp.frequency.value = 900; lp.type = 'lowpass'; lp.frequency.value = 6500; MU.rain = AC.createGain(); MU.rain.gain.value = 0; sr.connect(hp).connect(lp).connect(MU.rain).connect(AC.destination); sr.start(); } // pluie : bruit filtré en boucle
  MU.rain.gain.setTargetAtTime(opt.sound && !demo && S && !S.over && V.STYLES[opt.style3].rain ? (paused ? .012 : .03) : 0, AC.currentTime, .6);
  const on = opt.music !== false && opt.sound && !demo && S && !S.over, T16 = 60 / 98 / 4, nowA = AC.currentTime;
  MU.out.gain.setTargetAtTime(on ? (paused ? .25 : .5) : 0, nowA, .4); if (!on) { MU.next = 0; return; }
  MU.heat *= Math.exp(-(nowA - MU.last) / 7); MU.last = nowA; MU.lvl += (Math.min(1, MU.heat) - MU.lvl) * .15; const L = paused ? 0 : MU.lvl; if (!MU.next) { MU.next = nowA + .06; MU.step = 0; } else if (MU.next < nowA) { const k = Math.ceil((nowA + .05 - MU.next) / T16); MU.step += k; MU.next += k * T16; } // en retard (téléphone occupé) : on saute des notes sans perdre la mesure
  while (MU.next < nowA + .4) { const s = MU.step, t = MU.next, bar = (s >> 4) & 3, ch = CHORDS[bar], b = s & 15;
    if (b === 0) for (const m of ch) { mNote(hz(m), t, T16 * 17, 'sawtooth', .04, 500 + L * 900, .5); mNote(hz(m) * 1.006, t, T16 * 17, 'sawtooth', .032, 500 + L * 900, .6); }
    if (L > .12 && (b & 1) === 0) mNote(hz(ch[0] - 24 + ((b & 7) === 6 ? 12 : 0)), t, T16 * 1.8, 'sawtooth', .09 + L * .05, 260 + L * 500, .01);
    if (L > .22) { const k = [0, 1, 2, 3, 2, 1, 2, 3][b & 7], up = (s >> 3) & 1 ? 12 : 0; mNote(hz(ch[k] + 12 + up), t, T16 * 1.4, 'square', .02 + L * .035, 1200 + L * 2600, .005, 1); }
    if (L > .3 && (b & 1) === 0) mHit(t, .04, .03 + L * .04, 'highpass', 7000);
    if (L > .45 && (b & 3) === 0) mKick(t, .28 + L * .2);
    if (L > .55 && (b & 7) === 4) mHit(t, .16, .1 + L * .1, 'bandpass', 1900);
    if (L > .8 && (b === 14 || b === 15)) mHit(t, .05, .09, 'bandpass', 2600);
    MU.step++; MU.next += T16; }
}
setInterval(musicTick, 60);
window.LZdbg = { MU, get AC() { return AC; }, vox: (f, g) => { lastVox = -9; voice(f, g); } }; // pour les tests automatiques
// Voix des unités, fabriquées par le code : une source riche en harmoniques passe dans deux filtres « voyelle », avec un timbre par faction.
const VOX = { crazy: { f: 210, w: 'sawtooth', syl: [[1, 1.5, 800, 1300, .11], [1.5, 1.2, 650, 1900, .13]], n: .5 }, priest: { f: 150, w: 'square', syl: [[1, 1, 400, 2200, .14], [1.335, 1.335, 350, 2400, .2]], ring: 55 },
  tough: { f: 92, w: 'sawtooth', syl: [[1.1, .8, 550, 950, .2]], n: .25 }, yakuza: { f: 180, w: 'sawtooth', syl: [[1.3, 1, 750, 1500, .08], [1, .75, 500, 1000, .1]] } };
let lastVox = -9;
function voice(fac, go) {
  if (!opt.sound || !AC || AC.state !== 'running' || demo || now - lastVox < 1.4) return; const v = VOX[fac]; if (!v) return; lastVox = now;
  let t = AC.currentTime + .01; const syl = go ? v.syl : v.syl.slice(0, 1), det = 1 + (Math.random() - .5) * .08;
  for (const [p0, p1, f1, f2, d] of syl) { const o = AC.createOscillator(), g = AC.createGain(), mix = AC.createGain(); o.type = v.w; o.frequency.setValueAtTime(v.f * p0 * det, t); o.frequency.linearRampToValueAtTime(v.f * p1 * det, t + d);
    g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(.16, t + .015); g.gain.setValueAtTime(.16, t + d * .6); g.gain.linearRampToValueAtTime(0, t + d);
    for (const [fq, q, k] of [[f1, 7, 1], [f2, 9, .6]]) { const b = AC.createBiquadFilter(), bg = AC.createGain(); b.type = 'bandpass'; b.frequency.value = fq; b.Q.value = q; bg.gain.value = k; o.connect(b).connect(bg).connect(mix); }
    if (v.ring) { const m = AC.createOscillator(), mg = AC.createGain(); m.frequency.value = v.ring; mg.gain.value = .5; m.connect(mg).connect(mix.gain); m.start(t); m.stop(t + d + .02); }
    mix.connect(g).connect(AC.destination); o.start(t); o.stop(t + d + .02);
    if (v.n) { const n = AC.sampleRate * d | 0, bf = AC.createBuffer(1, n, AC.sampleRate), dd = bf.getChannelData(0); for (let i = 0; i < n; i++) dd[i] = (Math.random() * 2 - 1) * (1 - i / n); const sr = AC.createBufferSource(), ng = AC.createGain(), nf = AC.createBiquadFilter(); nf.type = 'bandpass'; nf.frequency.value = f2; nf.Q.value = 2; sr.buffer = bf; ng.gain.value = .06 * v.n; sr.connect(nf).connect(ng).connect(AC.destination); sr.start(t); }
    t += d + .03; }
}
const voxSel = L => { const u = L.find(e => !T[e.t].b && T[e.t].arm === 'inf'); if (u) voice(S.fac[ME], 0); };
function snd(k) {
  if (!opt.sound || !AC || AC.state !== 'running' || demo) return;
  if (k !== 'ui' && k !== 'ok' && k !== 'err') MU.heat = Math.min(1.6, MU.heat + (k === 'ult' || k === 'bigboom' ? .5 : k === 'alert' || k === 'siren' ? .3 : .07));
  if (k === 'ui') tone(900, 700, .05, 'square', .04);
  else if (k === 'ok') { tone(520, 520, .09, 'triangle', .1); tone(780, 780, .14, 'triangle', .1, .09); }
  else if (k === 'err') tone(160, 110, .16, 'sawtooth', .07);
  else if (k === 'alert') { for (let i = 0; i < 3; i++) { tone(880, 880, .12, 'square', .07, i * .3); tone(660, 660, .12, 'square', .07, i * .3 + .15); } }
  else if (k === 'boom') noise(.5, .35, 700);
  else if (k === 'bigboom') { noise(1.1, .6, 400); tone(90, 30, .9, 'sine', .4); }
  else if (k === 'ult') { noise(3.2, .7, 900); tone(60, 28, 3, 'sawtooth', .25); tone(1800, 200, 1.2, 'sine', .12); }
  else if (k === 'siren') { for (let i = 0; i < 4; i++) tone(500, 1000, .5, 'sawtooth', .08, i * .55); }
  else if (now - lastShot > .07) { lastShot = now; const f = { kin: [700, 300, .05, 'square'], rail: [1800, 300, .18, 'sawtooth'], arc: [1200, 900, .07, 'square'], can: [200, 60, .16, 'sawtooth'], mis: [500, 900, .2, 'triangle'], pla: [150, 500, .3, 'sine'], las: [1500, 700, .1, 'sine'], chain: [1400, 500, .09, 'sawtooth'], volt: [1700, 400, .14, 'sawtooth'], bolt: [900, 1500, .1, 'sine'], pist: [800, 350, .04, 'square'], flam: [220, 140, .2, 'sawtooth'], bat: [260, 90, .08, 'triangle'], ham: [140, 50, .16, 'triangle'], kat: [2200, 1200, .07, 'sine'] }[k]; if (f) tone(f[0], f[1], f[2], f[3], .035); }
}

/* ---------- messages ---------- */
let toastT = 0, alertT = 0, alertAt = null, lastAttack = -99;
function toast(s) { $('toast').textContent = s; $('toast').hidden = false; toastT = now + 2.6; }
function alertMsg(s, x, y, dur) { $('alert').textContent = s; $('alert').hidden = false; alertT = now + (dur || 5); alertAt = x === undefined ? null : { x, y }; }
let resvH = '';
const ultName = s => (Z.FACTIONS[S.fac[s]].ult || {}).n || 'Léviathan';
const facName = s => Z.FACTIONS[S.fac[s]].n;

/* ---------- partie ---------- */
function newGame() {
  const others = Object.keys(Z.FACTIONS).filter(f => f !== opt.fac).sort(() => Math.random() - .5).slice(0, opt.n);
  const seed = (Math.random() * 2 ** 31) | 0, n = opt.n + 1;
  begin(Z.create({ seed, n, fac: [opt.fac, ...others], lvl: opt.lvl, auto: [null, ...others.map(() => opt.lvl)] }));
  const b = S.start[ME]; V.cam.x = b.x; V.cam.y = b.y; const [w, h] = V.size(); V.cam.d = w < h ? 40 : 30; save();
}
function begin(state, cam) {
  S = state; demo = false; paused = false; acc = 0; ui.sel.clear(); ui.ghost = ui.aim = ui.box = null; ui.retreat = false; lastAttack = -99;
  document.documentElement.style.setProperty('--team', V.CSS[S.fac[ME]]);
  V.load(S, ME); if (cam) Object.assign(V.cam, cam);
  if (iconFac !== S.fac[ME]) { icons = V.icons(S.fac[ME]); iconFac = S.fac[ME]; }
  for (const id of ['menu', 'pause', 'end']) $(id).hidden = true; $('hud').hidden = false; $('alert').hidden = true;
  setTab('build'); selbar(); layout();
}
function startDemo() { demo = true; S = Z.create({ seed: (Math.random() * 1e9) | 0, n: 2, auto: ['normal', 'normal'] }); V.load(S, -1); ui.sel.clear(); ui.ghost = ui.aim = null; $('hud').hidden = true; }
function save() { if (!S || demo || S.over) return; store.set(KEY, JSON.stringify({ sim: Z.save(S), cam: { x: V.cam.x, y: V.cam.y, d: V.cam.d } })); }
function loadSaved(raw) { try { const o = typeof raw === 'string' ? JSON.parse(raw) : raw, st = Z.load(o.sim); if (st.over || st.auto[0]) return false; begin(st, o.cam); return true; } catch (e) { return false; } }
function toMenu() { $('pause').hidden = $('end').hidden = true; $('menu').hidden = false; $('resume').hidden = !store.get(KEY); startDemo(); }
function setPause(p) { if (demo || !S || S.over) return; paused = p; $('pause').hidden = !p; if (p) { save(); $('pinfo').textContent = `Carte n° ${S.seed >>> 0} · ${S.n - 1} adversaire${S.n > 2 ? 's' : ''} · ${Z.LEVELS[S.lvl].n}. La partie est enregistrée.`; pauseLabels(); } else audio(); }
function pauseLabels() { $('pink').textContent = 'Contours dessinés : ' + (opt.ink === false ? 'non' : 'oui'); $('pmusic').textContent = 'Musique : ' + (opt.music === false ? 'coupée' : 'activée'); $('psound').textContent = 'Son : ' + (opt.sound ? 'activé' : 'coupé'); $('phint').textContent = 'Conseils : ' + (opt.hints ? 'affichés' : 'masqués'); $('pstyle').textContent = 'Style visuel : ' + V.STYLES[opt.style3].n + ' (toucher pour changer)'; $('pqual').textContent = 'Graphismes : ' + (opt.quality ? (opt.perf ? 'automatiques, allégés pour la fluidité (palier ' + opt.perf + ' sur 4)' : 'qualité maximale, réglage automatique') : 'rapides (sans ombres)'); $('pquit').textContent = 'Abandonner la partie'; }
function finish() {
  const win = S.over.win === ME; store.del(KEY); $('end').hidden = false; $('hud').hidden = true;
  $('etitle').textContent = win ? 'Victoire' : 'Défaite'; $('etext').textContent = (win ? 'Le fond du lac est à toi.' : 'Ton dernier bâtiment est tombé.') + ` Durée : ${clock(S.t)}. Carte n° ${S.seed >>> 0}.`;
  $('estats').innerHTML = '<table><tr><th>Faction</th><th>Lumen</th><th>Unités</th><th>Détruits</th><th>Pertes</th></tr>' + S.fac.map((f, s) => `<tr><td><i class="dot" style="background:${V.CSS[f]}"></i>${Z.FACTIONS[f].n}${s === ME ? ' (toi)' : ''}</td><td>${Math.round(S.st[s].lum)}</td><td>${S.st[s].made}</td><td>${S.st[s].kill + S.st[s].razed}</td><td>${S.st[s].lost}</td></tr>`).join('') + '</table>';
  snd(win ? 'ok' : 'err');
}
const clock = t => String(t / 60 | 0).padStart(2, '0') + ':' + String(t % 60 | 0).padStart(2, '0');

/* ---------- événements du moteur ---------- */
function drain() {
  for (const e of S.ev) {
    V.event(e, now); if (demo) continue;
    const near = e.x !== undefined && Z.hyp(e.x - V.cam.x, e.y - V.cam.y) < V.cam.d * .9 && S.vis[ME][Z.clamp(e.y | 0, 0, S.N - 1) * S.N + Z.clamp(e.x | 0, 0, S.N - 1)];
    if (e.k === 'shot') { if (near) snd(e.w); }
    else if (e.k === 'die') { if (near) snd(e.b ? 'bigboom' : 'boom'); if (e.b && e.s === ME) { alertMsg('Bâtiment perdu : ' + T[e.t].n, e.x, e.y); V.ping(e.x, e.y, '#ff5a4f', now); } }
    else if (e.k === 'hit') { if (e.s === ME && (e.b || S.map.get(e.id)?.t === 'drone') && S.t - lastAttack > 12 && !S.strikes.length) { lastAttack = S.t; alertMsg(e.b ? 'Ta base est attaquée' : 'Tes drones sont attaqués', e.x, e.y); V.ping(e.x, e.y, '#ff5a4f', now); snd('alert'); } }
    else if (e.k === 'sdwarn') { snd('siren'); alertMsg(S.t > 3000 ? 'Mort subite : 50 minutes de jeu. Dans 3 minutes, le camp le plus fort l’emporte.' : 'Mort subite : toutes les réserves sont vides. Dans 3 minutes, le camp le plus fort l’emporte.', undefined, undefined, 8); }
    else if (e.k === 'tidewarn') { snd('alert'); toast('La marée de lumen monte : le rivage va changer dans 25 secondes !'); }
    else if (e.k === 'tide') { const c = { ...V.cam }; V.load(S, ME); Object.assign(V.cam, c); snd('alert'); toast('La marée a redessiné le rivage.'); }
    else if (e.k === 'pact') { if (e.v === ME && Math.abs(S.t - (window._pact ?? -999)) > 90) { window._pact = S.t; snd('alert'); toast('Tu domines : les autres factions se liguent contre toi !'); } }
    else if (e.k === 'built') { if (e.s === ME) { snd('ok'); toast((e.cap ? 'Bâtiment piraté : ' : 'Construction terminée : ') + T[e.t].n); } }
    else if (e.k === 'ready') { if (e.s === ME) snd('ui'); }
    else if (e.k === 'tech') { if (e.s === ME) { snd('ok'); toast(Z.RESEARCH[e.t].n + ' : recherche terminée'); } }
    else if (e.k === 'level') { if (e.s === ME) { snd('ok'); toast(e.l === 3 ? 'Noyau niveau 3 : le Léviathan est à tes ordres' : 'Noyau niveau 2'); } else if (e.l === 3) toast(facName(e.s) + ' peut appeler le Léviathan'); }
    else if (e.k === 'ultwarn') { V.ping(e.x, e.y, '#ffffff', now); snd('siren'); if (e.s === ME) alertMsg(ultName(ME) + ' : le Léviathan approche', e.x, e.y, 9); else alertMsg(`Alerte : ${ultName(e.s)}, frappe du Léviathan (${facName(e.s)}) dans 9 s. Touche ici pour voir où.`, e.x, e.y, 9); }
    else if (e.k === 'ult') snd('ult');
    else if (e.k === 'emp') { if (near) snd('rail'); }
    else if (e.k === 'conv') { if (e.s === ME) toast('Piratage réussi : ' + T[e.t].n); else if (near) toast('Un de tes véhicules a été piraté'); }
    else if (e.k === 'elim') { if (e.s !== ME) { toast(facName(e.s) + ' est éliminé'); snd('ok'); } }
    else if (e.k === 'over') finish();
  }
  S.ev.length = 0;
}

/* ---------- sélection et ordres ---------- */
const mine = () => [...ui.sel].map(i => S.map.get(i)).filter(e => e && e.s === ME);
const myUnits = () => mine().filter(e => !T[e.t].b);
function select(list) { ui.sel = new Set(list.map(e => e.id)); selbar(); }
function selbar() {
  const el = $('selbar'), L = [...ui.sel].map(i => S.map.get(i)).filter(Boolean);
  if (!L.length || ui.ghost || ui.aim) { el.hidden = true; return; }
  el.hidden = false; const own = L[0].s === ME, e = L[0], d = T[e.t]; let h;
  if (!own) h = `<b>${d.n} · ${facName(e.s)}</b>`;
  else if (d.b) h = `<b>${d.n}</b>` + (e.prog >= 1 ? `<button data-a="rep" aria-pressed="${!!e.rep}">Réparer</button>` : '') + `<button data-a="sell">Vendre</button>`;
  else { const c = {}; for (const u of L) c[u.t] = (c[u.t] || 0) + 1; const k = Object.keys(c); h = `<b>${k.length === 1 ? c[k[0]] + ' ' + T[k[0]].n : L.length + ' unités'}</b><button data-a="stop">Stop</button>` + (L.some(u => T[u.t].w) ? `<button data-a="ret" aria-pressed="${ui.retreat}">Repli</button>` : '') + `<button data-a="scrap" aria-pressed="${!!ui.scrap}">Démanteler</button>`; }
  el.innerHTML = h + '<button data-a="x" aria-label="Désélectionner">✕</button>';
}
let sellArm = 0;
$('selbar').onclick = ev => {
  const a = ev.target.dataset.a; if (!a) return; snd('ui'); const L = mine();
  if (a === 'x') ui.sel.clear();
  else if (a === 'stop') Z.cmd.order(S, ME, L.map(e => e.id), 'stop');
  else if (a === 'scrap') { if (!ui.scrap) { ui.scrap = true; setTimeout(() => { if (ui.scrap) { ui.scrap = false; selbar(); } }, 3000); toast('Démanteler ' + L.length + ' unité' + (L.length > 1 ? 's' : '') + ' pour ' + L.reduce((x, e) => x + Math.round(T[e.t].cost * .5 * e.hp / e.mhp), 0) + ' lumen ? Touche encore pour confirmer.'); } else { ui.scrap = false; const v = Z.cmd.scrap(S, ME, L.map(e => e.id)); ui.sel.clear(); toast('Unités démantelées : +' + v + ' lumen'); } }
  else if (a === 'ret') { ui.retreat = !ui.retreat; if (ui.retreat) toast('Repli : le prochain déplacement ignore les ennemis'); }
  else if (a === 'rep') Z.cmd.repair(S, ME, L[0].id);
  else if (a === 'sell') { if (now < sellArm) { Z.cmd.sell(S, ME, L[0].id); ui.sel.clear(); } else { sellArm = now + 3; ev.target.textContent = 'Confirmer ?'; return; } }
  selbar();
};
function pickEnt(p, touch) {
  let best = null, bs = 1;
  for (const o of V.scr.values()) { const d = T[o.e.t], r = Math.max(touch ? 26 : 14, (d.b ? d.size * .5 : d.r * 1.3) * o.s), q = Z.hyp(p.x - o.x, (p.y - (o.y - (d.b ? 0 : .3 * o.s))) * 1.2) / r + (d.b ? .25 : 0); if (q < bs) { bs = q; best = o.e; } }
  return best;
}
let lastTap = { t: 0, type: '' };
function tap(p, touch, shift) {
  if (ui.ghost) { moveGhost(p); if (!touch) confirmOk(); return; }
  if (ui.aim) { moveAim(p); if (!touch) confirmOk(); return; }
  const e = pickEnt(p, touch), g = V.pickGround(p.x, p.y), units = myUnits();
  if (e && e.s === ME) {
    if (T[e.t].b) select([e]);
    else if (now - lastTap.t < .4 && lastTap.type === e.t) { const [w, h] = V.size(); select([...V.scr.values()].filter(o => o.e.s === ME && o.e.t === e.t && o.x > 0 && o.y > 0 && o.x < w && o.y < h).map(o => o.e)); }
    else if (shift) { ui.sel.has(e.id) ? ui.sel.delete(e.id) : ui.sel.add(e.id); selbar(); }
    else select([e]);
    lastTap = { t: now, type: e.t }; snd('ui'); if (e.s === ME) voxSel([e]); return;
  }
  if (e) { if (units.length) { Z.cmd.order(S, ME, units.map(u => u.id), 'attack', e.x, e.y, e.id); V.event({ k: 'order', x: e.x, y: e.y, c: '255,90,80' }, now); snd('ui'); if (units.some(u => T[u.t].arm === 'inf')) voice(S.fac[ME], 1); } else select([e]); return; }
  if (!g || g.x < 0 || g.y < 0 || g.x >= S.N || g.y >= S.N) return;
  if (units.length) {
    const cr = S.crm[(g.y | 0) * S.N + (g.x | 0)] > 0 && units.some(u => u.t === 'drone');
    Z.cmd.order(S, ME, units.map(u => u.id), cr ? 'harvest' : ui.retreat ? 'move' : 'amove', g.x, g.y);
    V.event({ k: 'order', x: g.x, y: g.y, c: cr ? '255,79,216' : ui.retreat ? '255,255,255' : '90,255,150' }, now); snd('ui'); if (units.some(u => T[u.t].arm === 'inf')) voice(S.fac[ME], 1); if (ui.retreat) { ui.retreat = false; selbar(); }
  } else { const b = mine()[0]; if (b && T[b.t].b && !['reacteur', 'tourelle', 'labo'].includes(b.t)) { Z.cmd.rally(S, ME, b.id, g.x, g.y); toast('Point de ralliement fixé'); snd('ui'); } else if (ui.sel.size) { ui.sel.clear(); selbar(); } }
}
function boxSelect(b) {
  const x0 = Math.min(b.x0, b.x1), x1 = Math.max(b.x0, b.x1), y0 = Math.min(b.y0, b.y1), y1 = Math.max(b.y0, b.y1);
  let L = [...V.scr.values()].filter(o => o.e.s === ME && !T[o.e.t].b && o.x >= x0 && o.x <= x1 && o.y >= y0 && o.y <= y1).map(o => o.e);
  if (L.some(e => T[e.t].w)) L = L.filter(e => T[e.t].w);
  if (L.length) { select(L); snd('ui'); voxSel(L); }
  setBoxMode(false);
}
function setBoxMode(v) { ui.boxMode = v; $('bbox').setAttribute('aria-pressed', v); }

/* ---------- construction et visée ---------- */
function ghostAt(t, x, y) { const z = T[t].size, tx = Math.round(x - z / 2), ty = Math.round(y - z / 2), why = Z.canPlace(S, ME, t, tx, ty); return { t, tx, ty, ok: !why, why }; }
function startPlace(t) {
  let best = null; const c = V.cam;
  for (let r = 0; r < 12 && !best; r++) for (let i = 0; i < Math.max(1, r * 8); i++) { const a = i / Math.max(1, r * 8) * 6.283, g = ghostAt(t, c.x + Math.cos(a) * r, c.y + Math.sin(a) * r); if (g.ok) { best = g; break; } }
  ui.ghost = best || ghostAt(t, c.x, c.y); ui.aim = null; confirmBar();
}
function moveGhost(p) { const g = V.pickGround(p.x, p.y); if (g) { ui.ghost = ghostAt(ui.ghost.t, g.x, g.y); confirmBar(); } }
function aimCheck(a) { const i = Z.clamp(a.y | 0, 0, S.N - 1) * S.N + Z.clamp(a.x | 0, 0, S.N - 1), in_ = a.x >= 0 && a.y >= 0 && a.x < S.N && a.y < S.N; a.ok = in_ && (a.k === 'ult' ? S.exp[ME][i] : S.vis[ME][i]) === 1; a.why = a.ok ? '' : a.k === 'ult' ? 'Zone jamais explorée' : 'Zone hors de vue'; return a; }
function startAim(k) { ui.aim = aimCheck({ k, x: V.cam.x, y: V.cam.y, r: k === 'ult' ? Z.ULT.r : 4.2 }); ui.ghost = null; confirmBar(); toast(k === 'ult' ? 'Déplace la cible sur une base ennemie, puis valide. Une seule frappe par partie.' : 'Place l’impulsion sur des ennemis en vue : ils sont paralysés 7 secondes.'); }
function moveAim(p) { const g = V.pickGround(p.x, p.y); if (g) { ui.aim.x = g.x; ui.aim.y = g.y; aimCheck(ui.aim); confirmBar(); } }
function confirmBar() {
  const m = ui.ghost || ui.aim; $('confirm').hidden = !m; selbar(); if (!m) return;
  $('cwhy').textContent = m.ok ? (ui.ghost ? T[m.t].n : m.k === 'ult' ? ultName(ME) + ' : ' + Z.FACTIONS[S.fac[ME]].ult.d : 'Impulsion IEM') : m.why; $('cok').disabled = !m.ok; $('cok').textContent = ui.ghost ? 'Construire' : 'Tirer';
}
function confirmOk() {
  if (ui.ghost) { const g = ui.ghost, w = Z.cmd.place(S, ME, g.t, g.tx, g.ty); if (w) { toast(w); snd('err'); if (w !== 'Lumen insuffisant') return; } else snd('ui'); ui.ghost = null; }
  else if (ui.aim) { const a = ui.aim; if (!(a.k === 'ult' ? Z.cmd.ultFire(S, ME, a.x, a.y) : Z.cmd.empFire(S, ME, a.x, a.y))) { toast(a.why || 'Impossible ici'); snd('err'); return; } ui.aim = null; }
  confirmBar();
}
$('cok').onclick = confirmOk;
$('cno').onclick = () => { ui.ghost = ui.aim = null; confirmBar(); };

/* ---------- panneau de production ---------- */
const GLYPH = { blindage: '<path d="M16 4l10 4v8c0 7-5 10-10 12C11 26 6 23 6 16V8z"/>', surtension: '<path d="M18 3L8 18h7l-2 11 11-16h-7z"/>', soutes: '<path d="M5 11l11-6 11 6v11l-11 6-11-6zM5 11l11 6 11-6M16 17v11"/>' };
const TABS = { build: Z.BUILD, troops: [], veh: [], tech: ['noyau2', 'noyau3', 'blindage', 'surtension', 'soutes'] };
function setTab(t) {
  TABS.troops = ['explo', ...Z.FACTIONS[S.fac[ME]].troops]; TABS.veh = Z.FACTIONS[S.fac[ME]].veh;
  ui.tab = t; for (const b of $('tabs').children) b.setAttribute('aria-pressed', b.dataset.tab === t);
  $('cards').innerHTML = TABS[t].map(k => { const d = Z.def(k); return `<button class="card" data-t="${k}">${GLYPH[k] ? `<svg viewBox="0 0 32 32">${GLYPH[k]}</svg>` : `<img alt="" src="${icons[k] || ''}">`}<b>${d.n.replace('Noyau niveau', 'Noyau niv.')}</b><span class="cost">${d.cost}</span><i class="n" hidden></i><u class="bar"></u></button>`; }).join('');
  $('cards').scrollLeft = 0; setInfo(''); cards();
}
function setInfo(k) { ui.info = k; const d = k && Z.def(k); $('info').innerHTML = d ? `<b>${d.n}</b> · ${d.d}` : { build: 'Choisis un bâtiment, place le carré vert, puis valide.', troops: 'L’infanterie sort de la Clinique. Appui long sur une carte : annuler.', veh: 'Les véhicules sortent de l’Usine, les drones récolteurs du Noyau.', tech: 'Améliore le Noyau jusqu’au niveau 3 pour débloquer le Léviathan.' }[ui.tab]; }
function cards() {
  const q = {}, pr = {};
  for (const e of S.ents) if (e.s === ME && T[e.t].b) { e.q.forEach((x, i) => { q[x.t] = (q[x.t] || 0) + 1; if (!i) pr[x.t] = Math.max(pr[x.t] || 0, 1 - x.l / x.m); }); if (e.prog < 1) { q[e.t] = (q[e.t] || 0) + 1; pr[e.t] = Math.max(pr[e.t] || 0, e.prog); } }
  for (const c of $('cards').children) { const k = c.dataset.t, w = Z.cmd.whyNot(S, ME, k); c.classList.toggle('off', !!w && w !== 'Acquis'); c.classList.toggle('done', w === 'Acquis'); c.dataset.w = w; const n = c.querySelector('.n'); n.hidden = !q[k]; n.textContent = q[k] || ''; c.querySelector('.bar').style.width = (pr[k] || 0) * 100 + '%'; if (w === 'Acquis') c.querySelector('.cost').textContent = 'Acquis'; }
}
$('tabs').onclick = e => { if (e.target.dataset.tab) { setTab(e.target.dataset.tab); snd('ui'); } };
$('cards').onclick = e => {
  const c = e.target.closest('.card'); if (!c) return; const k = c.dataset.t; setInfo(k); audio();
  const w = Z.cmd.whyNot(S, ME, k); if (w) { toast(w === 'Acquis' ? 'Déjà acquis' : w); snd('err'); return; }
  if (T[k] && T[k].b) { startPlace(k); snd('ui'); } else { const r = Z.cmd.train(S, ME, k); if (r) { toast(r); snd('err'); } else snd('ui'); }
  cards();
};
$('cards').oncontextmenu = e => { e.preventDefault(); const c = e.target.closest('.card'); if (c && !(T[c.dataset.t] && T[c.dataset.t].b)) { Z.cmd.cancel(S, ME, c.dataset.t); toast('Commande annulée, lumen remboursé'); cards(); } };

/* ---------- affichage tête haute ---------- */
let hudT = 0, miniT = 0;
function hint() {
  const c = {}; let army = 0; for (const e of S.ents) if (e.s === ME) { c[e.t] = (c[e.t] || 0) + 1; if (T[e.t].w && !T[e.t].b) army++; }
  const p = S.pw[ME];
  if (!c.noyau && S.money[ME] < 2000) return 'Plus de Noyau : protège tes bâtiments restants.';
  if (S.res && S.res[ME] < 15 && S.res[ME] > 0) return `Réserve presque vide : plus que ${S.res[ME]} unités formables. Chaque perte compte, attaque groupé.`;
  if (Z.pop(S, ME) >= Z.CAP - 1 && c.labo) return 'Effectif au maximum : sélectionne des unités faibles et touche deux fois Démanteler pour faire de la place.';
  if (!c.reacteur) return 'Onglet Bâtir : pose un Réacteur près du Noyau pour avoir de l’énergie.';
  if (!c.raffinerie) return 'Pose une Raffinerie près des cristaux roses : elle arrive avec un drone récolteur.';
  if (p.low) return 'Énergie insuffisante, tout tourne au ralenti : ajoute un Réacteur.';
  if (!c.caserne) return 'Pose une Clinique pour former de l’infanterie.';
  if (army < 5) return `Onglet Troupes : forme quelques unités (${T[Z.FACTIONS[S.fac[ME]].troops[0]].n}) pour défendre ta base.`;
  if (!c.usine) return 'Pose une Usine pour produire motos, chars et drones.';
  if ((c.drone || 0) < 4) return 'Onglet Véhicules : ajoute des drones récolteurs pour gagner plus de lumen.';
  if (!c.tourelle) return 'Une ou deux Tourelles protègent la base pendant que ton armée attaque.';
  if (!c.labo) return 'Pose un Labo : il débloque les améliorations, l’IEM et le Noyau niveau 3.';
  if (S.lv[ME] < 3) return 'Onglet Tech : améliore le Noyau jusqu’au niveau 3 pour débloquer le Léviathan.';
  if (Z.cmd.ultReady(S, ME)) return 'Le Léviathan est prêt : bouton à droite, puis vise une base ennemie.';
  if (army >= 8) return 'Bouton Armée, puis touche la base ennemie pour lancer l’assaut.';
  return 'Renforce ton armée, puis attaque avec le bouton Armée.';
}
function hud() {
  if (now > toastT) $('toast').hidden = true; if (now > alertT) $('alert').hidden = true;
  if (now < hudT) return; hudT = now + .2;
  const p = S.pw[ME]; $('money').textContent = Math.floor(S.money[ME]); $('pw').textContent = p.p - p.c; $('power').classList.toggle('low', p.low); $('pop').textContent = Z.pop(S, ME) + '/' + Z.CAP + (S.res ? ' · ' + S.res[ME] : ''); $('clock').textContent = clock(S.t); if (S.res) { const h = S.fac.map((f, i) => i === ME ? '' : `<span class="${S.dead[i] ? 'out' : ''}"><i style="background:${V.CSS[f]}"></i>${S.res[i]}</span>`).join(''); if (h !== resvH) $('resv').innerHTML = resvH = h; }
  cards(); const has = Z.has(S, ME, 'labo');
  $('bemp').hidden = !has; if (has) { const l = S.emp[ME] - S.t; $('bemp').textContent = l > 0 ? 'IEM ' + Math.ceil(l) + ' s' : 'IEM'; $('bemp').style.opacity = l > 0 ? .5 : 1; }
  $('bult').hidden = !Z.cmd.ultReady(S, ME); if ($('bult').textContent !== ultName(ME)) $('bult').textContent = ultName(ME);
  $('hint').hidden = !opt.hints; if (opt.hints) $('hint').textContent = hint();
  for (const id of [...ui.sel]) if (!S.map.get(id)) { ui.sel.delete(id); selbar(); }
  if (ui.ghost) { const g = ui.ghost, why = Z.canPlace(S, ME, g.t, g.tx, g.ty); if (why !== g.why) { g.why = why; g.ok = !why; confirmBar(); } }
  if (now > miniT) { miniT = now + .3; V.minimap($('mini'), now); }
}
function layout() { V.resize(); document.documentElement.style.setProperty('--ph', $('panel').offsetHeight + 'px'); }
$('bbase').onclick = () => { const b = S.ents.find(e => e.s === ME && e.t === 'noyau') || S.ents.find(e => e.s === ME && T[e.t].b); if (b) { V.cam.x = b.x; V.cam.y = b.y; } };
$('barmy').onclick = () => { const L = S.ents.filter(e => e.s === ME && !T[e.t].b && T[e.t].w); if (L.length) { select(L); toast(L.length + ' unités de combat sélectionnées'); } else toast('Aucune unité de combat'); snd('ui'); };
$('bbox').onclick = () => { setBoxMode(!ui.boxMode); if (ui.boxMode) toast('Glisse le doigt pour encadrer des unités'); };
$('bemp').onclick = () => { if (Z.cmd.empReady(S, ME)) startAim('emp'); else toast('IEM en recharge'); };
$('bult').onclick = () => startAim('ult');
$('alert').onclick = () => { if (alertAt) { V.cam.x = alertAt.x; V.cam.y = alertAt.y; } $('alert').hidden = true; };
$('hint').onclick = () => { opt.hints = false; store.set(OPT, JSON.stringify(opt)); toast('Conseils masqués. Tu peux les réafficher depuis la pause.'); };
$('bpause').onclick = () => setPause(true); $('bpause2').onclick = () => setPause(true);
$('pgo').onclick = () => setPause(false);
$('pphoto').onclick = () => { setPause(false); $('hud').hidden = true; $('xphoto').hidden = false; };
$('xphoto').onclick = () => { $('hud').hidden = false; $('xphoto').hidden = true; };
$('pmusic').onclick = () => { opt.music = opt.music === false; store.set(OPT, JSON.stringify(opt)); pauseLabels(); };
$('psound').onclick = () => { opt.sound = !opt.sound; store.set(OPT, JSON.stringify(opt)); pauseLabels(); };
$('phint').onclick = () => { opt.hints = !opt.hints; store.set(OPT, JSON.stringify(opt)); pauseLabels(); };
$('pink').onclick = () => { opt.ink = opt.ink === false; store.set(OPT, JSON.stringify(opt)); V.setInk(opt.ink); pauseLabels(); };
$('pqual').onclick = () => { opt.quality = opt.quality ? 0 : 1; opt.perf = 0; V.setPerf(0); store.set(OPT, JSON.stringify(opt)); V.setQuality(opt.quality); pauseLabels(); };
$('pstyle').onclick = () => { const k = Object.keys(V.STYLES); opt.style3 = k[(k.indexOf(opt.style3) + 1) % k.length]; store.set(OPT, JSON.stringify(opt)); V.setStyle(opt.style3); pauseLabels(); };
let quitArm = 0;
$('pquit').onclick = () => { if (performance.now() < quitArm) { quitArm = 0; if (S && !S.over && !S.dead[ME] && !demo) { Z.cmd.giveup(S, ME); setPause(false); toast('Autodestruction enclenchée'); } else { store.del(KEY); toMenu(); } } else { quitArm = performance.now() + 3000; $('pquit').textContent = 'Touche encore pour confirmer l’abandon'; } };
$('eagain').onclick = toMenu;

/* ---------- carte réduite ---------- */
const mini = $('mini');
const miniGo = e => { const r = mini.getBoundingClientRect(); V.cam.x = (e.clientX - r.left) / r.width * S.N; V.cam.y = (e.clientY - r.top) / r.height * S.N; };
mini.onpointerdown = e => { mini.setPointerCapture(e.pointerId); miniGo(e); };
mini.onpointermove = e => { if (e.buttons || e.pointerType === 'touch') miniGo(e); };

/* ---------- doigts et souris sur la carte ---------- */
const fx = $('fx'), pts = new Map(); let ges = null;
const pos = e => { const r = fx.getBoundingClientRect(); return { x: e.clientX - r.left, y: e.clientY - r.top }; };
const pan = (dx, dy) => { const s = V.scale(); V.cam.x -= dx / s; V.cam.y -= dy / (s * V.sinP); };
fx.onpointerdown = e => {
  if (demo || paused || !S) return; audio(); try { fx.setPointerCapture(e.pointerId); } catch (x) { }
  const p = pos(e), touch = e.pointerType !== 'mouse'; pts.set(e.pointerId, p);
  if (pts.size === 1) {
    ges = { k: 'tap', x0: p.x, y0: p.y, touch, btn: e.button, shift: e.shiftKey, lp: 0 };
    if ((ui.ghost || ui.aim) && (touch || e.button === 0)) { ges.k = 'drag'; ui.ghost ? moveGhost(p) : moveAim(p); }
    else if (touch && !ui.boxMode) ges.lp = setTimeout(() => { if (ges && ges.k === 'tap') { ges.k = 'box'; ui.box = { x0: p.x, y0: p.y, x1: p.x, y1: p.y }; if (navigator.vibrate) navigator.vibrate(15); } }, 420);
  } else if (pts.size === 2) { clearTimeout(ges && ges.lp); const [a, b] = [...pts.values()]; ges = { k: 'pinch', d: Z.hyp(a.x - b.x, a.y - b.y), cd: V.cam.d, mx: (a.x + b.x) / 2, my: (a.y + b.y) / 2 }; ui.box = null; }
};
fx.onpointermove = e => {
  const p = pos(e), o = pts.get(e.pointerId);
  if (!o) { if (e.pointerType === 'mouse' && !demo && S) { if (ui.ghost) moveGhost(p); else if (ui.aim) moveAim(p); } return; }
  pts.set(e.pointerId, p); if (!ges) return;
  if (ges.k === 'pinch' && pts.size >= 2) { const [a, b] = [...pts.values()], d = Z.hyp(a.x - b.x, a.y - b.y), mx = (a.x + b.x) / 2, my = (a.y + b.y) / 2; V.cam.d = ges.cd * ges.d / Math.max(20, d); pan(mx - ges.mx, my - ges.my); ges.mx = mx; ges.my = my; return; }
  if (ges.k === 'tap' && Z.hyp(p.x - ges.x0, p.y - ges.y0) > (ges.touch ? 10 : 5)) { clearTimeout(ges.lp); if (ges.touch ? ui.boxMode : ges.btn === 0) { ges.k = 'box'; ui.box = { x0: ges.x0, y0: ges.y0, x1: p.x, y1: p.y }; } else ges.k = 'pan'; }
  if (ges.k === 'pan') pan(p.x - o.x, p.y - o.y);
  else if (ges.k === 'box') { ui.box.x1 = p.x; ui.box.y1 = p.y; }
  else if (ges.k === 'drag') ui.ghost ? moveGhost(p) : ui.aim && moveAim(p);
};
const up = e => {
  const p = pts.get(e.pointerId); if (!p) return; pts.delete(e.pointerId); if (!ges) return; clearTimeout(ges.lp);
  if (ges.k === 'pinch') { ges = pts.size ? { k: 'none' } : null; return; }
  if (pts.size) return;
  if (e.type === 'pointerup') {
    if (ges.k === 'tap') tap(p, ges.touch, ges.shift);
    else if (ges.k === 'box') { if (Z.hyp(ui.box.x1 - ui.box.x0, ui.box.y1 - ui.box.y0) > 12) boxSelect(ui.box); }
    else if (ges.k === 'drag' && !ges.touch && Z.hyp(p.x - ges.x0, p.y - ges.y0) < 6) confirmOk();
  }
  ui.box = null; ges = null;
};
fx.onpointerup = up; fx.onpointercancel = up;
fx.oncontextmenu = e => e.preventDefault();
fx.onwheel = e => { e.preventDefault(); if (!demo) V.cam.d *= e.deltaY > 0 ? 1.1 : .9; };
const keys = new Set();
addEventListener('keydown', e => { if (demo || !S) return; keys.add(e.key.toLowerCase()); if (e.key === 'Escape') { if (ui.ghost || ui.aim) { ui.ghost = ui.aim = null; confirmBar(); } else { ui.sel.clear(); selbar(); } } else if (e.key === ' ') { e.preventDefault(); setPause(!paused); } else if (e.key === 'Enter' && (ui.ghost || ui.aim)) confirmOk(); });
addEventListener('keyup', e => keys.delete(e.key.toLowerCase()));
addEventListener('resize', layout);
document.addEventListener('visibilitychange', () => { if (document.hidden) { save(); if (!demo && S && !S.over) setPause(true); } });

/* ---------- menu ---------- */
function seg(id, key, cast) { const el = $(id), paint = () => { for (const b of el.children) b.setAttribute('aria-pressed', String(cast(b.dataset.v) === opt[key])); }; el.onclick = e => { const b = e.target.closest('button'); if (!b) return; opt[key] = cast(b.dataset.v); store.set(OPT, JSON.stringify(opt)); paint(); }; paint(); }
$('ofac').innerHTML = Object.entries(Z.FACTIONS).map(([k, f]) => `<button data-v="${k}" style="--c:${V.CSS[k]}">${f.n}<small>${f.style}</small><small>${f.bonus}</small><small>Ultime : ${f.ult.n}</small></button>`).join('');
seg('oenemies', 'n', Number); seg('olevel', 'lvl', String); seg('ofac', 'fac', String);
$('start').onclick = () => { audio(); newGame(); };
$('resume').onclick = () => { audio(); if (!loadSaved(store.get(KEY))) { store.del(KEY); $('resume').hidden = true; } };

/* ---------- boucle ---------- */
let saveT = 0;
function loop(ts) {
  requestAnimationFrame(loop); now = ts / 1000; const dt = Math.min(.1, now - last); last = now; if (!S) return;
  if (!paused && !S.over) {
    acc += dt; let n = 0; while (acc >= DT && n < 4) { Z.step(S); acc -= DT; n++; drain(); if (S.over) break; } if (n === 4) acc = 0;
    if (!demo) { const s = V.cam.d * dt * .9; if (keys.has('arrowleft') || keys.has('a')) V.cam.x -= s; if (keys.has('arrowright') || keys.has('d')) V.cam.x += s; if (keys.has('arrowup') || keys.has('w')) V.cam.y -= s; if (keys.has('arrowdown') || keys.has('s')) V.cam.y += s; }
  }
  if (S.over && !demo && $('end').hidden) finish();
  if (demo) { if (S.over || S.t > 600) startDemo(); const N = S.N; V.cam.x = N / 2 + Math.cos(now * .04) * N * .3; V.cam.y = N / 2 + Math.sin(now * .04) * N * .3; V.cam.d = 30; }
  V.frame(paused ? 1 : acc / DT, now, dt, ui);
  if (!demo && !S.over) { hud(); if (now > saveT) { saveT = now + 20; save(); } }
}
if (!V.STYLES[opt.style3]) opt.style3 = 'edge'; V.init($('gl'), fx); V.setPerf(Math.max(0, (opt.perf || 0) - 1)); V.onPerf = p => { opt.perf = p; store.set(OPT, JSON.stringify(opt)); pauseLabels(); }; V.setQuality(opt.quality); V.setStyle(opt.style3); V.setInk(opt.ink !== false);
const hot = window.claude && window.claude.hot;
if (hot && hot.snapshot) hot.snapshot(() => S && !demo && !S.over ? { sim: Z.save(S), cam: { x: V.cam.x, y: V.cam.y, d: V.cam.d } } : {});
const boot = d => { toMenu(); if (d && d.sim && loadSaved(d)) setPause(true); requestAnimationFrame(loop); };
if (hot && hot.ready) hot.ready(boot); else boot((hot && hot.data) || {});
window.Game = { get S() { return S; }, ui, opt, newGame, tap, setPause };
}
{ const l = document.getElementById('load'); if (l) l.remove(); }
