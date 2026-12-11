// Opens the game in a phone-sized headless Chrome straight from the files, the way the APK does,
// and fails if anything tries the network, a script error shows up, or the squad does not move.
import { chromium } from 'playwright';
import { fileURLToPath, pathToFileURL } from 'node:url';
import path from 'node:path';
import fs from 'node:fs';

const here = path.dirname(fileURLToPath(import.meta.url));
const page_url = pathToFileURL(path.join(here, '..', 'www', 'index.html')).href;
const out = path.join(here, 'out');
fs.mkdirSync(out, { recursive: true });
const sleep = ms => new Promise(r => setTimeout(r, ms));
const problems = [], notes = [];

const browser = await chromium.launch({ args: ['--enable-unsafe-swiftshader', '--use-angle=swiftshader', '--ignore-gpu-blocklist'] });

async function run(name, withApp) {
  const ctx = await browser.newContext({
    viewport: { width: 390, height: 780 }, deviceScaleFactor: 2, isMobile: true, hasTouch: true,
    userAgent: 'Mozilla/5.0 (Linux; Android 13; Pixel 6) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Mobile Safari/537.36'
  });
  const page = await ctx.newPage();
  page.on('pageerror', e => problems.push(`${name}: page error: ${e.message}`));
  page.on('console', m => { if (m.type() === 'error') problems.push(`${name}: console error: ${m.text()}`); });
  page.on('request', r => { if (!r.url().startsWith('file:') && !r.url().startsWith('data:') && !r.url().startsWith('blob:')) problems.push(`${name}: network request: ${r.url()}`); });
  await page.addInitScript(withApp => {
    window.__so = { auto: true };
    if (withApp) {
      window.__calls = [];
      window.AndroidApp = {
        version: () => '1.0.5', versionCode: () => 5,
        check: silent => { window.__calls.push(['check', silent]); setTimeout(() => window.__onUpdate({ state: 'available', version: '1.0.6', url: 'https://github.com/TIGO124/mobile-games/releases/download/serit-ordusu-v1.0.6/x.apk', silent }), 50); },
        download: (url, v) => { window.__calls.push(['download', url, v]); setTimeout(() => window.__onUpdate({ state: 'downloading', progress: .4 }), 50); },
        openUrl: () => {}
      };
    }
  }, withApp);
  await page.goto(page_url);
  await page.waitForFunction(() => window.__so && window.__so.st && window.__so.st.mode === 'menu', null, { timeout: 30000 });
  const startOff = await page.$eval('#bStart', b => b.disabled);
  if (startOff) problems.push(`${name}: Oyna button is disabled (Three.js did not load?)`);
  const modelsOk = await page.evaluate(() => window.__models >= 8);
  if (!modelsOk) problems.push(`${name}: Blender models did not load`);
  const fontsOk = await page.evaluate(() => document.fonts.check('40px "Serit Display"') && document.fonts.check('800 16px Nunito'));
  if (!fontsOk) problems.push(`${name}: bundled fonts did not load`);
  await sleep(2500);
  await page.screenshot({ path: path.join(out, `${name}-menu.png`) });

  if (withApp) {
    await page.waitForFunction(() => window.__calls.some(c => c[0] === 'check'), null, { timeout: 8000 }).catch(() => problems.push(`${name}: no update check on start`));
    const label = await page.$eval('#bUpd', b => b.textContent);
    if (label !== 'Yeni sürümü kur') problems.push(`${name}: update button says "${label}" after a newer release was reported`);
    await page.click('#bUpd');
    await sleep(300);
    const calls = await page.evaluate(() => window.__calls);
    if (!calls.some(c => c[0] === 'download')) problems.push(`${name}: tapping the update button did not start the download`);
    const msg = await page.$eval('#updMsg', p => p.textContent);
    if (!/İndiriliyor/.test(msg)) problems.push(`${name}: download progress not shown ("${msg}")`);
    await page.screenshot({ path: path.join(out, `${name}-update.png`) });
  }

  await page.click('#bStart');
  // software rendering in CI runs only a few frames a second, so wait for the new run to begin and ask for a small move
  await page.waitForFunction(() => window.__so.st.mode === 'play' && window.__so.st.sz > -1, null, { timeout: 15000 });
  const z0 = await page.evaluate(() => window.__so.st.sz);
  await sleep(20000);
  const st = await page.evaluate(() => window.__so.st);
  const info = `${name}: ${JSON.stringify(st)} quality ${JSON.stringify(await page.evaluate(() => window.__so.q || null))}`;
  console.log(info); notes.push(info);
  if (!(st.sz < z0 - 2) && st.mode === 'play') problems.push(`${name}: squad did not move (sz ${z0} -> ${st.sz})`);
  await page.screenshot({ path: path.join(out, `${name}-play.png`) });

  if (withApp) {
    const handled = await page.evaluate(() => window.__androidBack());
    const mode = await page.evaluate(() => window.__so.st.mode);
    const shown = await page.$eval('#pPause', p => !p.hidden);
    if (st.mode === 'play' && (!handled || !shown)) problems.push(`${name}: back button did not pause the game`);
    console.log(name, 'after back:', mode);
  }
  await ctx.close();
}

try {
  await run('browser', false);
  await run('app', true);
} catch (e) {
  problems.push('test crashed: ' + (e && e.stack || e));
} finally {
  await browser.close();
}
// ::error:: and ::notice:: lines show up as annotations on the GitHub check, so problems are readable without the log
const ann = (kind, t) => console.log(`::${kind}::${String(t).replace(/%/g, '%25').replace(/\r/g, '').replace(/\n/g, '%0A').slice(0, 900)}`);
for (const n of notes) ann('notice', n);
if (problems.length) { for (const p of problems.slice(0, 20)) ann('error', p); process.exit(1); }
console.log('Smoke test passed');
