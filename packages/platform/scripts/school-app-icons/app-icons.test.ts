import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { describe, expect, it } from 'vitest';

/**
 * The School mobile apps copy their launcher icons from assets/school/app-icons/, so a missing or
 * wrongly sized file breaks an app build far from here. One folder per app, each with the same
 * set: the full icon (1024, iOS and the store), its dark-mode version, and the two Android
 * adaptive layers (432, xxxhdpi), each beside the SVG it was rendered from by draw.py.
 */
const ROOT = join(__dirname, '../../assets/school/app-icons');
const APPS = ['student', 'parent', 'teacher', 'driver'];
const FILES: Record<string, number> = {
  icon: 1024,
  'icon-dark': 1024,
  'adaptive-background': 432,
  'adaptive-foreground': 432,
};

/** Width and height from a PNG's IHDR chunk. */
const pngSize = (bytes: Buffer) => {
  expect(bytes.subarray(1, 4).toString('ascii')).toBe('PNG');
  return { width: bytes.readUInt32BE(16), height: bytes.readUInt32BE(20) };
};

describe('School app icons', () => {
  for (const app of APPS) {
    for (const [name, side] of Object.entries(FILES)) {
      it(`${app}/${name} is a ${side} px PNG with its SVG source`, () => {
        expect(pngSize(readFileSync(join(ROOT, app, `${name}.png`)))).toEqual({
          width: side,
          height: side,
        });
        expect(readFileSync(join(ROOT, app, `${name}.svg`), 'utf8')).toMatch(
          /^<svg xmlns="http:\/\/www\.w3\.org\/2000\/svg" viewBox="0 0 1024 1024">/,
        );
      });
    }
    it(`${app} full icons have no transparency (the App Store refuses an alpha channel)`, () => {
      for (const name of ['icon', 'icon-dark']) {
        // IHDR colour type 2 = truecolour without alpha.
        expect(readFileSync(join(ROOT, app, `${name}.png`)).readUInt8(25)).toBe(2);
      }
    });
  }
});
