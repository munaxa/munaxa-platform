// The map search's place list (owner, 27 Dec 2026): areas, streets and landmarks with their
// Arabic and English names, taken from the same OpenStreetMap map file as maps.munaxa.com. Apps
// search it on the screen or phone itself, so nothing a person types leaves Munaxa.
//
// Pure helpers, shared by build-places.mjs and the tests.

/** Format of places/jordan-v1.json. Bump the file name when the format changes. */
export const PLACES_FORMAT = 1;

/** Landmark kinds worth searching for (Protomaps `pois` kinds). Shops and food are left out. */
export const POI_KINDS = new Set([
  'school',
  'kindergarten',
  'university',
  'college',
  'hospital',
  'clinic',
  'mall',
  'supermarket',
  'place_of_worship',
  'park',
  'hotel',
  'bank',
  'fuel',
  'pharmacy',
  'stadium',
  'sports_centre',
  'attraction',
  'library',
  'police',
  'post_office',
  'townhall',
  'embassy',
  'residential',
  'bus_station',
]);

/** Kinds as written in the file (short), in search rank order: areas first. */
export const KIND = { city: 'c', area: 'a', street: 's', landmark: 'l' };

/** Longitude and latitude of a point inside tile z/x/y given in tile units (0..extent). */
export function tilePointToLngLat(z, x, y, px, py, extent) {
  const n = 2 ** z;
  const lng = ((x + px / extent) / n) * 360 - 180;
  const merc = Math.PI * (1 - (2 * (y + py / extent)) / n);
  const lat = (Math.atan(Math.sinh(merc)) * 180) / Math.PI;
  return [round5(lng), round5(lat)];
}

/** About 1 m. */
export function round5(v) {
  return Math.round(v * 1e5) / 1e5;
}

/** Straight-line distance in metres. */
export function distanceMetres(aLng, aLat, bLng, bLat) {
  const r = 6371000;
  const rad = (d) => (d * Math.PI) / 180;
  const dLat = rad(bLat - aLat);
  const dLng = rad(bLng - aLng);
  const h =
    Math.sin(dLat / 2) ** 2 + Math.cos(rad(aLat)) * Math.cos(rad(bLat)) * Math.sin(dLng / 2) ** 2;
  return 2 * r * Math.asin(Math.min(1, Math.sqrt(h)));
}

/** Whether a point is inside any polygon of a GeoJSON feature collection (ray casting). */
export function inArea(geojson, lng, lat) {
  for (const f of geojson.features) {
    const polys = f.geometry.type === 'Polygon' ? [f.geometry.coordinates] : f.geometry.coordinates;
    for (const poly of polys) {
      let inside = false;
      const ring = poly[0];
      for (let i = 0, j = ring.length - 1; i < ring.length; j = i++) {
        const [xi, yi] = ring[i];
        const [xj, yj] = ring[j];
        if (yi > lat !== yj > lat && lng < ((xj - xi) * (lat - yi)) / (yj - yi) + xi)
          inside = !inside;
      }
      if (inside) return true;
    }
  }
  return false;
}

/** The Arabic and English names of a feature, or null when it has none worth showing. */
export function namesOf(props) {
  const clean = (v) => (typeof v === 'string' ? v.trim().replace(/\s+/g, ' ') : '');
  const name = clean(props.name);
  const ar = clean(props['name:ar']) || (/[\u0600-\u06ff]/.test(name) ? name : '');
  let en = clean(props['name:en']) || (/^[\x20-\x7e]+$/.test(name) ? name : '');
  if (en === ar) en = '';
  if (!ar && !en) return null;
  if ((ar || en).length > 80) return null;
  return { ar, en };
}

/**
 * Street segments with the same name close together are one street: each group of points of a
 * name, chained within `metres`, becomes one entry at the point nearest the group's middle.
 */
export function groupStreets(points, metres = 1500) {
  const byName = new Map();
  for (const p of points) {
    const key = `${p.ar}|${p.en}`;
    const list = byName.get(key) ?? [];
    list.push(p);
    byName.set(key, list);
  }
  const out = [];
  for (const list of byName.values()) {
    const left = [...list];
    while (left.length > 0) {
      const group = [left.pop()];
      for (let i = 0; i < group.length; i++) {
        for (let j = left.length - 1; j >= 0; j--) {
          if (distanceMetres(group[i].lng, group[i].lat, left[j].lng, left[j].lat) <= metres) {
            group.push(left[j]);
            left.splice(j, 1);
          }
        }
      }
      const mLng = group.reduce((s, p) => s + p.lng, 0) / group.length;
      const mLat = group.reduce((s, p) => s + p.lat, 0) / group.length;
      let best = group[0];
      for (const p of group) {
        if (
          distanceMetres(p.lng, p.lat, mLng, mLat) < distanceMetres(best.lng, best.lat, mLng, mLat)
        )
          best = p;
      }
      out.push(best);
    }
  }
  return out;
}

/** The same name at (almost) the same place, seen in several tiles, is kept once. */
export function dedupe(entries, metres = 300) {
  const seen = new Map();
  const out = [];
  for (const e of entries) {
    const key = `${e.k}|${e.ar}|${e.en}`;
    const near = seen.get(key) ?? [];
    if (near.some((o) => distanceMetres(o.lng, o.lat, e.lng, e.lat) <= metres)) continue;
    near.push(e);
    seen.set(key, near);
    out.push(e);
  }
  return out;
}

/**
 * The file: `rows` are [kind, arabic, english, lng, lat, label row or -1], towns first, then
 * areas, streets and landmarks. A row's label is the area or town it is in.
 */
export function buildPlacesFile({ cities, areas, streets, landmarks, built }) {
  const all = [...cities, ...areas, ...streets, ...landmarks];
  // Labels: areas, and towns big enough to know (`big`). A wadi or a hamlet is searchable but
  // never names where something else is.
  const labels = [];
  all.forEach((e, i) => {
    if (e.k === KIND.area || (e.k === KIND.city && e.big)) labels.push(i);
  });
  // Labels by 0.1-degree cell (about 11 km), so each entry looks only at its neighbours.
  const cell = (v) => Math.floor(v * 10);
  const grid = new Map();
  for (const i of labels) {
    const key = `${cell(all[i].lng)}:${cell(all[i].lat)}`;
    grid.set(key, [...(grid.get(key) ?? []), i]);
  }
  const labelOf = (e) => {
    let best = -1;
    let bestD = Infinity;
    for (let dx = -2; dx <= 2; dx++) {
      for (let dy = -2; dy <= 2; dy++) {
        for (const i of grid.get(`${cell(e.lng) + dx}:${cell(e.lat) + dy}`) ?? []) {
          const z = all[i];
          // An area is labelled with its town; a street or landmark with its area or town.
          if (z === e || (e.k === KIND.area && z.k === KIND.area)) continue;
          // A town is labelled only by a big town nearby, and a big town by nothing.
          if (e.k === KIND.city && (e.big || z.k !== KIND.city)) continue;
          const d = distanceMetres(z.lng, z.lat, e.lng, e.lat);
          // An area within 3 km, else a town within 15 km. The nearer area wins.
          const reach = z.k === KIND.area ? 3000 : 15000;
          const score = z.k === KIND.area ? d : d + 2500;
          if (d <= reach && score < bestD) {
            best = i;
            bestD = score;
          }
        }
      }
    }
    return best;
  };
  const rows = all.map((e) => [e.k, e.ar, e.en, e.lng, e.lat, labelOf(e)]);
  return { format: PLACES_FORMAT, built, attribution: '© OpenStreetMap contributors', rows };
}
