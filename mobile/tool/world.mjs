// Makes assets/world.json, the country shapes of the map. Needed again only to change the shapes:
//   mkdir /tmp/world && cd /tmp/world && npm i world-atlas@2 mapshaper topojson-client i18n-iso-countries
//   node <repo>/mobile/tool/world.mjs
// Shapes: Natural Earth 1:50m, public domain.
import { createRequire } from 'node:module';
import { readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

const require = createRequire(join(process.cwd(), 'x.js'));
const mapshaper = require('mapshaper');
const topojson = require('topojson-client');
const iso = require('i18n-iso-countries');

const { places } = JSON.parse(readFileSync(new URL('../assets/content.json', import.meta.url), 'utf8'));
const known = {};
for (const [name, [, , code]] of Object.entries(places)) known[code] ??= name;
const names = new Intl.DisplayNames(['az'], { type: 'region' });

// Crimea belongs to Ukraine, Northern Cyprus to Cyprus and Somaliland to Somalia, as the UN has them.
const unnumbered = { Kosovo: 'XK', 'N. Cyprus': 'CY', Somaliland: 'SO' };
const inCrimea = ([[x, y]]) => x > 32 && x < 37 && y > 44 && y < 46.5;
const topology = JSON.parse(readFileSync(join(process.cwd(), 'node_modules/world-atlas/countries-50m.json'), 'utf8'));
const features = [];
// The shapes go around the globe, so lands that cross the date line (Chukotka, Fiji) are cut there in two.
const crosses = (ring) => ring.some(([x], i) => i && Math.abs(x - ring[i - 1][0]) > 180);
const cut = (rings) => {
  if (!rings.some(crosses)) return [rings];
  const past = rings.map((ring) => ring.map(([x, y]) => [x < 0 ? x + 360 : x, y]));
  return [past.map((ring) => ring.map(([x, y]) => [Math.min(x, 180), y])), past.map((ring) => ring.map(([x, y]) => [Math.max(x, 180) - 360, y]))];
};
for (const { id, properties, geometry } of topojson.feature(topology, topology.objects.countries).features) {
  const country = iso.numericToAlpha2(id) ?? unnumbered[properties.name];
  if (!country || country === 'AQ') continue;
  for (const coordinates of (geometry.type === 'Polygon' ? [geometry.coordinates] : geometry.coordinates).flatMap(cut)) {
    const code = country === 'RU' && inCrimea(coordinates[0]) ? 'UA' : country;
    features.push({ type: 'Feature', properties: { code }, geometry: { type: 'Polygon', coordinates } });
  }
}
const out = await mapshaper.applyCommands(
  '-i in.json -dissolve code -simplify 32% keep-shapes -clean -o out.json format=geojson precision=0.01',
  { 'in.json': JSON.stringify({ type: 'FeatureCollection', features }) },
);
const world = {};
for (const { properties, geometry } of JSON.parse(out['out.json']).features) {
  const parts = geometry.type === 'Polygon' ? [geometry.coordinates] : geometry.coordinates;
  // Each part: the outline, then its holes; every ring is lng, lat, lng, lat… in hundredths of a degree.
  world[properties.code] = {
    name: known[properties.code] ?? (properties.code === 'XK' ? 'Kosovo' : names.of(properties.code)),
    parts: parts.map((rings) => rings.map((ring) => ring.slice(0, -1).flatMap(([x, y]) => [Math.round(x * 100), Math.round(y * 100)]))),
  };
}
writeFileSync(new URL('../assets/world.json', import.meta.url), JSON.stringify(world) + '\n');
console.log(Object.keys(world).length, 'countries');
