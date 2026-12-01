// Writes styles/<flavor>-<lang>.json for the current map file, and checks that every font stack
// they use is in the fonts folder (so no label silently fails to draw).
//
//   node build-styles.mjs --base-url https://maps.munaxa.com/ --tiles tiles/munaxa-20261201.pmtiles \
//     --assets assets/<basemaps-assets commit> --assets-dir <checkout> --out <dir>/styles
import { existsSync, mkdirSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { parseArgs } from 'node:util';
import { FLAVORS, LANGUAGES, buildStyle, checkStyle, fontStacks } from './lib.mjs';

const { values } = parseArgs({
  options: {
    'base-url': { type: 'string' },
    tiles: { type: 'string' },
    assets: { type: 'string' },
    'assets-dir': { type: 'string' },
    out: { type: 'string' },
  },
});
for (const k of ['base-url', 'tiles', 'assets', 'assets-dir', 'out']) {
  if (!values[k]) throw new Error(`--${k} is required`);
}

mkdirSync(values.out, { recursive: true });
const problems = [];
for (const flavor of FLAVORS) {
  if (!existsSync(join(values['assets-dir'], 'sprites', 'v4', `${flavor}.json`))) {
    problems.push(`sprite missing: ${flavor}`);
  }
  for (const lang of LANGUAGES) {
    const style = buildStyle({
      baseUrl: values['base-url'],
      tilesKey: values.tiles,
      assetsPrefix: values.assets,
      flavor,
      lang,
    });
    problems.push(...checkStyle(style, values['base-url']).map((e) => `${flavor}-${lang}: ${e}`));
    for (const stack of fontStacks(style)) {
      // MapLibre asks for each font of a stack; the assets have one folder per font.
      for (const font of stack.split(',')) {
        if (!existsSync(join(values['assets-dir'], 'fonts', font, '0-255.pbf'))) {
          problems.push(`${flavor}-${lang}: font missing: ${font}`);
        }
      }
    }
    writeFileSync(join(values.out, `${flavor}-${lang}.json`), JSON.stringify(style));
    console.log(`styles/${flavor}-${lang}.json: ${style.layers.length} layers`);
  }
}
if (problems.length > 0) {
  console.error(problems.join('\n'));
  process.exit(1);
}
