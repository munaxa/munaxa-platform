# Munaxa maps

Munaxa's own map, shared by every app (School's Live buses page and phone apps now; Work's
geofenced check-in later). One map file built from OpenStreetMap in the PMTiles format, with its
styles, fonts and icons, in a private S3 bucket behind CloudFront at `https://maps.munaxa.com/`.
No map server runs and no outside map service is called.

| Piece | Where |
| --- | --- |
| Bucket, CloudFront, certificate, publisher role | `infra/aws/bootstrap/maps.tf` (root applies, `-var maps_enabled=true`, then `maps_host_enabled=true`) |
| Monthly refresh (build, check, publish) | `.github/workflows/maps-refresh.yml` |
| Region (Jordan now; add a country as another feature) | `region.geojson` |
| Styles and checks | `lib.mjs`, `build-styles.mjs`, `check-tiles.mjs`, `test/` (`npm test`) |
| Map search place list (country outline: `search-area.geojson`, Natural Earth, public domain) | `places-lib.mjs`, `build-places.mjs` |

## What an app uses

| URL | What |
| --- | --- |
| `https://maps.munaxa.com/styles/light-en.json` | Light map, English labels |
| `https://maps.munaxa.com/styles/light-ar.json` | Light map, Arabic labels |
| `https://maps.munaxa.com/styles/dark-en.json`, `dark-ar.json` | Dark map |
| `https://maps.munaxa.com/styles/places-jordan-v1.json` | Map search: areas, towns, streets and landmarks in Arabic and English (about 300 KB compressed). `rows` are `[kind, arabic, english, lng, lat, label row or -1]`, kind `c` town, `a` area, `s` street, `l` landmark. Apps search it on the device, so nothing typed is sent anywhere. |

- **Web (MapLibre GL JS):** register the PMTiles protocol once (`pmtiles` npm package:
  `maplibregl.addProtocol('pmtiles', new Protocol().tile)`), then pass the style URL. The page's
  Content-Security-Policy needs `https://maps.munaxa.com` in `connect-src`. The web origin must be
  in `maps_allowed_origins` (bootstrap variable; CORS).
- **Phone apps (MapLibre Native through `maplibre_gl`):** pass the style URL. PMTiles is built in.

The styles name only `maps.munaxa.com`; `npm test` and the refresh refuse a style that names any
other host. Attribution (OpenStreetMap, Protomaps) is in every style and MapLibre shows it.

## Refresh

On the 2nd of each month the workflow extracts the region from the newest Protomaps daily build,
checks it (vector tiles, zoom 0 to 15, covers the region, street data in Amman), and uploads a new,
immutably named map file, then the styles that point at it (5-minute cache). Map files older than
40 days that no style names are removed. A pull request that changes this folder or the workflow
builds and checks everything without publishing.
