// Convertit des modèles GLB (packs Quaternius, CC0) en géométries compactes pour le jeu : node bake.js liste.json sortie.js
const { chromium } = require('/opt/node-tools/node_modules/playwright'), fs = require('fs');
(async () => { const list = JSON.parse(fs.readFileSync(process.argv[2])), out = {};
  const b = await chromium.launch(), pg = await b.newPage(); pg.on('pageerror', e => console.log('PAGEERR', e.message));
  await pg.goto('http://localhost:8766/bake.html'); await pg.waitForFunction(() => document.title === 'ready');
  for (const it of list) { try { const r = await pg.evaluate(x => window.bake(x), it); out[it.n] = { k: r.k, g: r.g, v: r.v, i: r.i }; if (Object.keys(r.at).length) { out[it.n].at = r.at; console.log('   ', JSON.stringify(r.at)); } console.log(it.n.padEnd(14), 'verts', r.nv, 'tris', r.nt, 'size', r.size.join(' x '), '|', r.g.map(g => g[0] + g[1] + (g[2] ? '!' : '') + ':' + g[3]).join(' ')); } catch (e) { console.log(it.n, 'FAILED', e.message.slice(0, 300)); } }
  await b.close(); const js = '// Modèles 3D : Quaternius (quaternius.com) et Kenney (kenney.nl, la moto), licence CC0. Fichier généré par bake.js, ne pas modifier à la main.\nwindow.LZA = ' + JSON.stringify(out) + ';\n'; fs.writeFileSync(process.argv[3], js); console.log('total', (js.length / 1024 | 0) + ' KB'); })();
