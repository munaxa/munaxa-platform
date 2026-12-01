import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import {
  FLAVORS,
  LANGUAGES,
  buildStyle,
  checkStyle,
  fontStacks,
  regionBounds,
  styleUrls,
  tileAt,
} from '../lib.mjs';

const args = {
  baseUrl: 'https://maps.munaxa.com/',
  tilesKey: 'tiles/munaxa-20261201.pmtiles',
  assetsPrefix: 'assets/028c18f713baecad011301ff7a69acc39bcc2ae7',
};

test('every style is valid and names only the map host', () => {
  for (const flavor of FLAVORS) {
    for (const lang of LANGUAGES) {
      const style = buildStyle({ ...args, flavor, lang });
      assert.deepEqual(checkStyle(style, args.baseUrl), [], `${flavor}-${lang}`);
      assert.equal(
        style.sources.protomaps.url,
        'pmtiles://https://maps.munaxa.com/tiles/munaxa-20261201.pmtiles',
      );
      assert.equal(
        style.glyphs,
        'https://maps.munaxa.com/assets/028c18f713baecad011301ff7a69acc39bcc2ae7/fonts/{fontstack}/{range}.pbf',
      );
      assert.equal(
        style.sprite,
        `https://maps.munaxa.com/assets/028c18f713baecad011301ff7a69acc39bcc2ae7/sprites/v4/${flavor}`,
      );
      assert.match(style.sources.protomaps.attribution, /OpenStreetMap/);
    }
  }
});

test('the check refuses any other host', () => {
  const style = buildStyle({ ...args, flavor: 'light', lang: 'en' });
  style.glyphs = 'https://protomaps.github.io/basemaps-assets/fonts/{fontstack}/{range}.pbf';
  assert.match(checkStyle(style, args.baseUrl).join('\n'), /outside the map host/);
  const look = buildStyle({ ...args, flavor: 'light', lang: 'en' });
  look.sources.protomaps.url = 'pmtiles://https://maps.munaxa.com.evil.example/tiles/x.pmtiles';
  assert.match(checkStyle(look, args.baseUrl).join('\n'), /outside the map host/);
});

test('a base URL is https://<host>/ only, and paths are plain', () => {
  assert.throws(() =>
    buildStyle({ ...args, baseUrl: 'http://maps.munaxa.com/', flavor: 'light', lang: 'en' }),
  );
  assert.throws(() =>
    buildStyle({ ...args, baseUrl: 'https://maps.munaxa.com/x/', flavor: 'light', lang: 'en' }),
  );
  assert.throws(() => buildStyle({ ...args, tilesKey: 'tiles/a b"', flavor: 'light', lang: 'en' }));
  assert.throws(() => buildStyle({ ...args, flavor: 'neon', lang: 'en' }));
});

test('Arabic and English styles use the asset fonts', () => {
  const ar = fontStacks(buildStyle({ ...args, flavor: 'light', lang: 'ar' }));
  const en = fontStacks(buildStyle({ ...args, flavor: 'dark', lang: 'en' }));
  for (const stacks of [ar, en]) {
    assert.ok(stacks.includes('Noto Sans Regular'), stacks.join('|'));
    for (const s of stacks) assert.match(s, /^Noto Sans /);
  }
  assert.ok(styleUrls(buildStyle({ ...args, flavor: 'light', lang: 'ar' })).length >= 3);
});

test('the region is Jordan and Amman is inside it', () => {
  const [w, s, e, n] = regionBounds(
    JSON.parse(readFileSync(new URL('../region.geojson', import.meta.url), 'utf8')),
  );
  assert.ok(w < 35.0 && e > 39.2 && s < 29.2 && n > 33.3);
  assert.ok(w < 35.93 && 35.93 < e && s < 31.95 && 31.95 < n);
  assert.deepEqual(tileAt(0, 0, 1), { x: 1, y: 1 });
  assert.deepEqual(tileAt(35.9284, 31.9539, 14), { x: 9827, y: 6655 });
});
