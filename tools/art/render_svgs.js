// Render the inspiration SVGs to PNG with headless Chromium (Playwright).
//   node tools/art/render_svgs.js [--sheet out.png]
// art/inspiration/exploration/<group>/<name>.svg -> assets/Images/explore/<group>/<name>.png
// --sheet also writes a labelled contact sheet of every piece.
const fs = require('fs');
const path = require('path');
const { chromium } = require('playwright');

const ROOT = path.resolve(__dirname, '..', '..');
const SRC = path.join(ROOT, 'art', 'inspiration', 'exploration');
const DST = path.join(ROOT, 'assets', 'Images', 'explore');

function listSvgs(dir) {
  const out = [];
  for (const group of fs.readdirSync(dir)) {
    const gdir = path.join(dir, group);
    if (!fs.statSync(gdir).isDirectory()) continue;
    for (const f of fs.readdirSync(gdir).sort()) {
      if (f.endsWith('.svg')) out.push({ group, name: f.slice(0, -4), file: path.join(gdir, f) });
    }
  }
  return out;
}

(async () => {
  const sheetArg = process.argv.indexOf('--sheet');
  const sheet = sheetArg >= 0 ? process.argv[sheetArg + 1] : null;
  const browser = await chromium.launch();
  const page = await browser.newPage();
  const items = listSvgs(SRC);
  for (const it of items) {
    const src = fs.readFileSync(it.file, 'utf8');
    const m = src.match(/width="(\d+)" height="(\d+)"/);
    const w = +m[1], h = +m[2];
    await page.setViewportSize({ width: w, height: h });
    await page.setContent(`<html><body style="margin:0;background:transparent">${src}</body></html>`);
    const out = path.join(DST, it.group, it.name + '.png');
    fs.mkdirSync(path.dirname(out), { recursive: true });
    await page.screenshot({ path: out, omitBackground: true, clip: { x: 0, y: 0, width: w, height: h } });
    console.log('png', path.relative(ROOT, out));
  }
  if (sheet) {
    const cells = items.map(it => {
      const src = fs.readFileSync(it.file, 'utf8');
      return `<figure><div class="art">${src}</div><figcaption>${it.group}/${it.name}</figcaption></figure>`;
    }).join('');
    await page.setViewportSize({ width: 1600, height: 900 });
    await page.setContent(`<html><head><style>
      body{margin:0;padding:24px;background:#1b2028;font:14px sans-serif;color:#d8cfc0}
      h1{font-size:20px;margin:0 0 16px;color:#e5c34a}
      .grid{display:grid;grid-template-columns:repeat(6,1fr);gap:16px}
      figure{margin:0;background:#2a313c;border:1px solid #3a4452;border-radius:6px;padding:10px}
      .art{height:210px;display:flex;align-items:flex-end;justify-content:center}
      .art svg{max-width:100%;max-height:100%;height:auto;width:auto}
      figcaption{text-align:center;margin-top:6px;color:#a99f90}
    </style></head><body><h1>Exploration inspiration art (generated placeholders)</h1><div class="grid">${cells}</div></body></html>`);
    await page.screenshot({ path: sheet, fullPage: true });
    console.log('sheet', sheet);
  }
  await browser.close();
})();
