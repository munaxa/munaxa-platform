import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import {
  KIND,
  buildPlacesFile,
  dedupe,
  distanceMetres,
  groupStreets,
  inArea,
  namesOf,
  tilePointToLngLat,
} from '../places-lib.mjs';

const jordan = JSON.parse(readFileSync(new URL('../search-area.geojson', import.meta.url), 'utf8'));

test('the search area is Jordan, not the map rectangle', () => {
  assert.equal(inArea(jordan, 35.91, 31.95), true); // Amman
  assert.equal(inArea(jordan, 35.0, 29.53), true); // Aqaba
  assert.equal(inArea(jordan, 34.95, 29.55), false); // Eilat
  assert.equal(inArea(jordan, 36.29, 33.51), false); // Damascus
  assert.equal(inArea(jordan, 35.21, 31.77), false); // Jerusalem
});

test('a tile point becomes longitude and latitude', () => {
  const [lng, lat] = tilePointToLngLat(0, 0, 0, 2048, 2048, 4096);
  assert.equal(lng, 0);
  assert.equal(lat, 0);
});

test('keeps Arabic and English names, and drops nameless features', () => {
  assert.deepEqual(namesOf({ name: 'خلدا' }), { ar: 'خلدا', en: '' });
  assert.deepEqual(namesOf({ name: 'Carrefour', 'name:ar': 'كارفور' }), {
    ar: 'كارفور',
    en: 'Carrefour',
  });
  assert.deepEqual(namesOf({ name: 'شارع زهران', 'name:en': 'Zahran  Street' }), {
    ar: 'شارع زهران',
    en: 'Zahran Street',
  });
  assert.equal(namesOf({ kind: 'school' }), null);
});

test('street pieces of one name close together are one street; far apart stay two', () => {
  const p = (lng) => ({ k: KIND.street, ar: 'شارع مكة', en: 'Mecca Street', lng, lat: 31.97 });
  const out = groupStreets([p(35.85), p(35.855), p(35.86), p(35.0)]);
  assert.equal(out.length, 2);
  assert.ok(out.some((s) => s.lng === 35.855));
});

test('the same place seen in two tiles is kept once', () => {
  const e = { k: KIND.area, ar: 'خلدا', en: '', lng: 35.84, lat: 31.99 };
  assert.equal(dedupe([e, { ...e, lng: 35.8401 }, { ...e, lng: 35.9 }]).length, 2);
});

test('rows carry the nearest area or city as a label', () => {
  const amman = { k: KIND.city, ar: 'عمان', en: 'Amman', lng: 35.93, lat: 31.95, big: true };
  const wadi = { k: KIND.city, ar: 'وادي', en: '', lng: 35.841, lat: 31.99 };
  const khalda = { k: KIND.area, ar: 'خلدا', en: '', lng: 35.84, lat: 31.99 };
  const street = { k: KIND.street, ar: 'شارع خلدا', en: '', lng: 35.842, lat: 31.991 };
  const far = { k: KIND.landmark, ar: 'قلعة', en: 'Castle', lng: 35.7, lat: 31.18 };
  const file = buildPlacesFile({
    cities: [amman, wadi],
    areas: [khalda],
    streets: [street],
    landmarks: [far],
    built: '2026-12-27',
  });
  assert.equal(file.format, 1);
  const [ammanRow, wadiRow, khaldaRow, streetRow, farRow] = file.rows;
  assert.equal(ammanRow[5], -1);
  assert.equal(wadiRow[5], 0); // a hamlet is labelled by its town, and never labels anything
  assert.equal(khaldaRow[5], 0); // Khalda, Amman (not the hamlet next door)
  assert.equal(streetRow[5], 2); // Khalda Street, Khalda
  assert.equal(farRow[5], -1);
  assert.ok(distanceMetres(35.84, 31.99, 35.842, 31.991) < 300);
});
