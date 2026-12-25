const { chromium } = require('/opt/node-tools/node_modules/playwright');
(async () => { const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] }); const pg = await b.newPage({ viewport: { width: 900, height: 1200 } });
  pg.on('pageerror', e => console.log('PAGEERR', e.message)); pg.on('console', m => { if (m.type() === 'error') console.log('ERR', m.text().slice(0, 200)); });
  await pg.goto('file:///home/user/bake/preview.html?' + (process.argv[2] || '')); await pg.waitForFunction(() => document.title.startsWith('done'), null, { timeout: 60000 }); console.log(await pg.title()); await pg.screenshot({ path: process.argv[3] || '/tmp/prev.png' }); await b.close(); })();
