#!/usr/bin/env node
/**
 * Renders every .svg under <out-dir> (as written by draw.py) to a .png next to it: 1024 px for the
 * full icons (iOS and the store need 1024), 432 px for the Android adaptive layers (xxxhdpi, the
 * largest Android asks for).
 * The icons use SVG filters (soft shadows, chalk texture), so they are rendered by a real browser:
 * Playwright's Chromium. Playwright is not a dependency of the package; run this where it is
 * installed (`npx playwright install chromium` once), for example:
 *
 *   python3 draw.py ../../assets/school/app-icons && node render.mjs ../../assets/school/app-icons
 */
import { readdirSync, readFileSync, statSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { createRequire } from 'node:module';

// require(), not import: it also finds a globally installed Playwright (NODE_PATH).
const { chromium } = createRequire(import.meta.url)('playwright');

const root = resolve(process.argv[2] ?? '.');
const svgs = [];
const walk = (dir) => {
  for (const name of readdirSync(dir)) {
    const path = join(dir, name);
    if (statSync(path).isDirectory()) walk(path);
    else if (name.endsWith('.svg')) svgs.push(path);
  }
};
walk(root);

const browser = await chromium.launch();
for (const svg of svgs.sort()) {
  const side = /adaptive-/.test(svg) ? 432 : 1024;
  const page = await browser.newPage({
    viewport: { width: 1024, height: 1024 },
    deviceScaleFactor: side / 1024,
  });
  const markup = readFileSync(svg, 'utf8').replace(
    'viewBox="0 0 1024 1024">',
    'viewBox="0 0 1024 1024" width="1024" height="1024">',
  );
  await page.setContent(
    `<html><body style="margin:0;background:transparent">${markup}</body></html>`,
  );
  await page.waitForTimeout(100);
  const png = svg.replace(/\.svg$/, '.png');
  await page.screenshot({
    path: png,
    omitBackground: true,
    clip: { x: 0, y: 0, width: 1024, height: 1024 },
  });
  await page.close();
  console.log(`wrote ${png} (${side} px)`);
}
await browser.close();
