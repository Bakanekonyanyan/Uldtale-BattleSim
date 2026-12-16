// Render the enemy SVGs from tools/art/make_enemy_art.py to PNG (headless Chromium),
// trimmed to the drawing, plus a contact sheet next to the goblins for comparison.
//   node tools/art/render_enemy_art.js DIR [--sheet sheet.png]
const fs = require('fs');
const path = require('path');
const { chromium } = require('playwright');

(async () => {
  const dir = process.argv[2];
  const sheetArg = process.argv.indexOf('--sheet');
  const sheet = sheetArg >= 0 ? process.argv[sheetArg + 1] : null;
  const browser = await chromium.launch();
  const page = await browser.newPage();
  const names = fs.readdirSync(dir).filter(f => f.endsWith('.svg')).sort();
  for (const f of names) {
    const src = fs.readFileSync(path.join(dir, f), 'utf8');
    await page.setViewportSize({ width: 600, height: 800 });
    await page.setContent(`<html><body style="margin:0;background:transparent">${src}</body></html>`);
    const out = path.join(dir, f.replace('.svg', '.png'));
    await page.screenshot({ path: out, omitBackground: true, clip: { x: 0, y: 0, width: 600, height: 800 } });
    console.log('png', out);
  }
  if (sheet) {
    const root = path.resolve(__dirname, '..', '..');
    const gob = ['brute', 'mage', 'minion', 'hexer'].map(n => path.join(root, 'art_source/enemies/goblin', n + '.png'));
    const img = p => `data:image/png;base64,${fs.readFileSync(p).toString('base64')}`;
    const cell = (p, label) => `<div class="c"><img src="${img(p)}"><span>${label}</span></div>`;
    const rows = [
      ['goblin (yours)', gob.map((p, i) => cell(p, ['brute', 'mage', 'minion', 'hexer'][i]))],
      ['orc', ['brute', 'mage', 'minion', 'hexer'].map(n => cell(path.join(dir, `orc_${n}.png`), n))],
      ['troll', ['brute', 'mage', 'minion', 'hexer'].map(n => cell(path.join(dir, `troll_${n}.png`), n))],
    ];
    const html = `<html><body style="margin:0;background:#1a1520;font-family:sans-serif;color:#e8dfc9">
      <style>.r{display:flex;align-items:flex-end;gap:10px;padding:10px 16px}.c{width:270px;height:330px;display:flex;flex-direction:column;align-items:center;justify-content:flex-end;background:#2a2230;border-radius:4px}
      .c img{max-width:250px;max-height:290px;object-fit:contain}.c span{font-size:15px;padding:4px}.h{width:110px;font-size:18px;color:#dfa226;align-self:center}</style>
      ${rows.map(([h, cells]) => `<div class="r"><div class="h">${h}</div>${cells.join('')}</div>`).join('')}</body></html>`;
    await page.setViewportSize({ width: 1260, height: 1050 });
    await page.setContent(html);
    await page.waitForTimeout(200);
    await page.screenshot({ path: sheet, fullPage: true });
    console.log('sheet', sheet);
  }
  await browser.close();
})();
