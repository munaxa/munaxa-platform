// Checks a freshly extracted map file before it is published: a vector-tile PMTiles archive that
// covers the region (region.geojson) down to street level, with real data in Amman.
//
//   node check-tiles.mjs <file.pmtiles> region.geojson
import { openSync, readFileSync, readSync, closeSync } from 'node:fs';
import { PMTiles, TileType } from 'pmtiles';
import { regionBounds, tileAt } from './lib.mjs';

class LocalFile {
  constructor(path) {
    this.path = path;
    this.fd = openSync(path, 'r');
  }
  getKey() {
    return this.path;
  }
  async getBytes(offset, length) {
    const buf = Buffer.alloc(length);
    const read = readSync(this.fd, buf, 0, length, offset);
    return { data: buf.buffer.slice(buf.byteOffset, buf.byteOffset + read) };
  }
}

const [file, regionPath] = process.argv.slice(2);
if (!file || !regionPath) throw new Error('usage: check-tiles.mjs <file.pmtiles> <region.geojson>');
const source = new LocalFile(file);
const archive = new PMTiles(source);
const h = await archive.getHeader();
const [w, s, e, n] = regionBounds(JSON.parse(readFileSync(regionPath, 'utf8')));
const problems = [];
const slack = 0.5; // extract rounds to whole tiles

if (h.tileType !== TileType.Mvt) problems.push(`tile type ${h.tileType}, expected vector (MVT)`);
if (h.minZoom !== 0) problems.push(`min zoom ${h.minZoom}, expected 0`);
if (h.maxZoom < 14) problems.push(`max zoom ${h.maxZoom}, expected street level (14 or more)`);
if (h.minLon < w - slack || h.maxLon > e + slack || h.minLat < s - slack || h.maxLat > n + slack) {
  problems.push(
    `bounds ${h.minLon},${h.minLat},${h.maxLon},${h.maxLat} outside the region ${w},${s},${e},${n}`,
  );
}
if (h.minLon > w + slack || h.maxLon < e - slack || h.minLat > s + slack || h.maxLat < n - slack) {
  problems.push(
    `bounds ${h.minLon},${h.minLat},${h.maxLon},${h.maxLat} do not cover the region ${w},${s},${e},${n}`,
  );
}
// Amman, downtown: a street-level tile must hold data.
const amman = tileAt(35.9284, 31.9539, 14);
const tile = await archive.getZxy(14, amman.x, amman.y);
if (!tile || tile.data.byteLength < 1000)
  problems.push(`no street data in Amman (z14 ${amman.x}/${amman.y})`);
const meta = await archive.getMetadata();
const layers = (meta.vector_layers ?? []).map((l) => l.id);
for (const needed of ['roads', 'buildings', 'places', 'water']) {
  if (!layers.includes(needed)) problems.push(`layer ${needed} missing (has ${layers.join(', ')})`);
}
closeSync(source.fd);

console.log(
  JSON.stringify({
    zoom: [h.minZoom, h.maxZoom],
    bounds: [h.minLon, h.minLat, h.maxLon, h.maxLat],
    tiles: h.numAddressedTiles,
    ammanTileBytes: tile?.data.byteLength ?? 0,
    layers,
  }),
);
if (problems.length > 0) {
  console.error(problems.join('\n'));
  process.exit(1);
}
