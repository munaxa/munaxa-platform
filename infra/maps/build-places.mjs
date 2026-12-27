// Builds the map search's place list from a map file (see places-lib.mjs):
//
//   node build-places.mjs <file.pmtiles> region.geojson search-area.geojson <out.json>
//
// Cities and areas come from the `places` layer, streets from named `roads`, landmarks from a
// short list of `pois` kinds. Every tile of the region is read at street level (z14, z15 for
// landmarks), so the list matches what the map shows. Only places inside search-area.geojson (the
// country, not the map's rectangle) are kept.
import { openSync, readFileSync, readSync, closeSync, writeFileSync } from 'node:fs';
import { PMTiles } from 'pmtiles';
import { VectorTile } from '@mapbox/vector-tile';
import Pbf from 'pbf';
import { regionBounds, tileAt } from './lib.mjs';
import {
  KIND,
  POI_KINDS,
  buildPlacesFile,
  dedupe,
  groupStreets,
  inArea,
  namesOf,
  tilePointToLngLat,
} from './places-lib.mjs';

const [file, regionPath, areaPath, outPath] = process.argv.slice(2);
if (!file || !regionPath || !areaPath || !outPath) {
  throw new Error(
    'usage: build-places.mjs <file.pmtiles> <region.geojson> <search-area.geojson> <out.json>',
  );
}
const searchArea = JSON.parse(readFileSync(areaPath, 'utf8'));
const fd = openSync(file, 'r');
const archive = new PMTiles({
  getKey: () => file,
  getBytes: async (offset, length) => {
    const buf = Buffer.alloc(length);
    const read = readSync(fd, buf, 0, length, offset);
    return { data: buf.buffer.slice(buf.byteOffset, buf.byteOffset + read) };
  },
});
const header = await archive.getHeader();
const [w, s, e, n] = regionBounds(JSON.parse(readFileSync(regionPath, 'utf8')));

/** Calls `visit(layerName, feature, z, x, y)` for every feature of the given layers at zoom z. */
async function eachFeature(z, layers, visit) {
  const a = tileAt(w, n, z);
  const b = tileAt(e, s, z);
  for (let x = a.x; x <= b.x; x++) {
    for (let y = a.y; y <= b.y; y++) {
      const tile = await archive.getZxy(z, x, y);
      if (!tile) continue;
      const vt = new VectorTile(new Pbf(new Uint8Array(tile.data)));
      for (const name of layers) {
        const layer = vt.layers[name];
        if (!layer) continue;
        for (let i = 0; i < layer.length; i++) visit(name, layer.feature(i), z, x, y, layer.extent);
      }
    }
  }
}

/** A point of the feature inside its tile: the point itself, or the middle vertex of a line. */
function pointOf(feature, z, x, y, extent) {
  const rings = feature.loadGeometry();
  const all = rings.flat();
  if (all.length === 0) return null;
  let p = all[Math.floor(all.length / 2)];
  if (feature.type === 3) {
    // Polygon: its average vertex.
    p = {
      x: all.reduce((t, q) => t + q.x, 0) / all.length,
      y: all.reduce((t, q) => t + q.y, 0) / all.length,
    };
  }
  if (p.x < 0 || p.y < 0 || p.x > extent || p.y > extent) return null; // in the tile's buffer
  const [lng, lat] = tilePointToLngLat(z, x, y, p.x, p.y, extent);
  if (lng < w || lng > e || lat < s || lat > n || !inArea(searchArea, lng, lat)) return null;
  return { lng, lat };
}

const cities = [];
const areas = [];
const streetPoints = [];
const landmarks = [];
const z14 = Math.min(14, header.maxZoom);
await eachFeature(z14, ['places', 'roads'], (layer, f, z, x, y, extent) => {
  const names = namesOf(f.properties);
  if (!names) return;
  const at = pointOf(f, z, x, y, extent);
  if (!at) return;
  const kind = f.properties.kind;
  if (layer === 'places') {
    if (kind === 'locality') {
      const p = f.properties;
      const big = ['city', 'town'].includes(p.kind_detail) || (p.population_rank ?? 0) >= 6;
      cities.push({ k: KIND.city, ...names, ...at, big });
    } else if (kind === 'neighbourhood' || kind === 'macrohood')
      areas.push({ k: KIND.area, ...names, ...at });
  } else if (['highway', 'major_road', 'medium_road', 'minor_road'].includes(kind)) {
    streetPoints.push({ k: KIND.street, ...names, ...at });
  }
});
const z15 = Math.min(15, header.maxZoom);
await eachFeature(z15, ['pois'], (_layer, f, z, x, y, extent) => {
  if (!POI_KINDS.has(f.properties.kind)) return;
  const names = namesOf(f.properties);
  if (!names) return;
  const at = pointOf(f, z, x, y, extent);
  if (at) landmarks.push({ k: KIND.landmark, ...names, ...at });
});
closeSync(fd);

const out = buildPlacesFile({
  cities: dedupe(cities, 2000),
  areas: dedupe(areas, 1000),
  streets: groupStreets(streetPoints),
  landmarks: dedupe(landmarks),
  built: new Date().toISOString().slice(0, 10),
});
const json = JSON.stringify(out);
writeFileSync(outPath, json);
const count = (k) => out.rows.filter((r) => r[0] === k).length;
console.log(
  JSON.stringify({
    rows: out.rows.length,
    cities: count(KIND.city),
    areas: count(KIND.area),
    streets: count(KIND.street),
    landmarks: count(KIND.landmark),
    bytes: json.length,
  }),
);
// Jordan has thousands of named places; far fewer means a broken map file.
if (count(KIND.area) < 100 || count(KIND.street) < 1000) {
  console.error('Too few places: the map file looks incomplete');
  process.exit(1);
}
