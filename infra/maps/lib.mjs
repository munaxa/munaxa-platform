// Shared by build-styles.mjs, check-tiles.mjs and the tests: Munaxa's map styles and the checks
// that keep every request on Munaxa's own map host.
import { layers, namedFlavor } from '@protomaps/basemaps';
import { validateStyleMin } from '@maplibre/maplibre-gl-style-spec';

export const FLAVORS = ['light', 'dark'];
export const LANGUAGES = ['en', 'ar'];

const SAFE_PATH = /^[A-Za-z0-9._/-]+$/;

/** One style: Protomaps' basemap layers over Munaxa's own tiles, fonts and icons. */
export function buildStyle({ baseUrl, tilesKey, assetsPrefix, flavor, lang }) {
  const base = new URL(baseUrl);
  if (base.protocol !== 'https:' || base.pathname !== '/' || base.search || base.hash) {
    throw new Error(`base URL must be https://<host>/ (got ${baseUrl})`);
  }
  if (!SAFE_PATH.test(tilesKey) || !SAFE_PATH.test(assetsPrefix)) {
    throw new Error('tiles key and assets prefix are plain paths');
  }
  if (!FLAVORS.includes(flavor) || !LANGUAGES.includes(lang)) {
    throw new Error(`unknown flavor or language: ${flavor} ${lang}`);
  }
  const origin = base.origin;
  return {
    version: 8,
    name: `Munaxa ${flavor} (${lang})`,
    sources: {
      protomaps: {
        type: 'vector',
        url: `pmtiles://${origin}/${tilesKey}`,
        attribution:
          '<a href="https://www.openstreetmap.org/copyright">© OpenStreetMap contributors</a> · <a href="https://github.com/protomaps/basemaps">Protomaps</a>',
      },
    },
    glyphs: `${origin}/${assetsPrefix}/fonts/{fontstack}/{range}.pbf`,
    sprite: `${origin}/${assetsPrefix}/sprites/v4/${flavor}`,
    layers: layers('protomaps', namedFlavor(flavor), { lang }),
  };
}

/** Every font stack a style's layers can ask for (literal arrays, also inside expressions). */
export function fontStacks(style) {
  const stacks = new Set();
  const walk = (value) => {
    if (!Array.isArray(value)) return;
    if (value.length > 0 && value.every((v) => typeof v === 'string') && !isOperator(value[0])) {
      stacks.add(value.join(','));
      return;
    }
    value.forEach(walk);
  };
  for (const layer of style.layers) {
    const font = layer.layout?.['text-font'];
    if (font !== undefined) walk(font);
  }
  return [...stacks];
}

const OPERATORS = new Set([
  'literal',
  'case',
  'match',
  'step',
  'coalesce',
  'get',
  '==',
  'interpolate',
]);
const isOperator = (s) => OPERATORS.has(s);

/** Every absolute URL a style names (sources, glyphs, sprite). */
export function styleUrls(style) {
  const urls = [style.glyphs, style.sprite];
  for (const source of Object.values(style.sources)) {
    if (source.url) urls.push(source.url.replace(/^pmtiles:\/\//, ''));
    for (const tile of source.tiles ?? []) urls.push(tile);
  }
  return urls.filter(Boolean);
}

/** Refuses a style MapLibre would reject or that names any host other than the map host. */
export function checkStyle(style, baseUrl) {
  const errors = validateStyleMin(style).map((e) => e.message);
  const origin = new URL(baseUrl).origin;
  for (const url of styleUrls(style)) {
    if (!url.startsWith(`${origin}/`)) errors.push(`outside the map host: ${url}`);
  }
  return errors;
}

/** The bounding box [west, south, east, north] of a GeoJSON FeatureCollection of polygons. */
export function regionBounds(geojson) {
  let w = 180,
    s = 90,
    e = -180,
    n = -90;
  for (const f of geojson.features) {
    const polys = f.geometry.type === 'Polygon' ? [f.geometry.coordinates] : f.geometry.coordinates;
    for (const poly of polys) {
      for (const [lng, lat] of poly[0]) {
        w = Math.min(w, lng);
        e = Math.max(e, lng);
        s = Math.min(s, lat);
        n = Math.max(n, lat);
      }
    }
  }
  return [w, s, e, n];
}

/** Web Mercator tile x/y at zoom z for a point. */
export function tileAt(lng, lat, z) {
  const n = 2 ** z;
  const x = Math.floor(((lng + 180) / 360) * n);
  const r = (lat * Math.PI) / 180;
  const y = Math.floor(((1 - Math.log(Math.tan(r) + 1 / Math.cos(r)) / Math.PI) / 2) * n);
  return { x, y };
}
