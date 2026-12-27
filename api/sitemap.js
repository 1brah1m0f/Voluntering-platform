import { SITE, readPublicOpportunities } from '../server/public-data.js';
import { allowRead } from '../server/http.js';

// Keep in sync with src/content/guides.ts and src/content/programs.ts.
const GUIDES = ['youth-exchange', 'motivation-letter', 'sending-organisation', 'visa-documents'];
const PROGRAMS = ['erasmus-plus', 'european-solidarity-corps', 'salto-youth', 'un-volunteers'];
// The ids in src/content/local-programs.json; tests/local-programs.test.mjs compares them.
const LOCAL = [
  'kelbecer-konulluleri', 'konullu-tebib', 'sabuncu-gencler-evi', 'asan-konulluleri', 'genc-dost', 'inkluziv-dost',
  'digidost', 'teledost', 'vergi-konulluleri', 'naxcivan-vergi-konulluleri', 'konullu-gomrukcu', 'kob-konulluleri',
  'edliyye-konulluleri', 'islahat-konulluleri', 'idea-konulluleri', 'qizil-aypara-konulluleri', 'irs-dostu',
  'turizm-konulluleri', 'miqrasiya-konulluleri', 'ekokonulluler', 'iqtisadiyyat-konulluleri',
  'sehersalma-konulluleri', 'asan-ttkf-konulluleri', 'aqrar-inkisaf-konulluleri', 'naxcivan-gencler-konulluleri',
  'aile-konulluleri', 'ailem-konulluleri', 'diaspor-konulluleri', 'gencler-idman-konulluleri', 'dim-konulluleri',
  'media-konulluleri', 'diplomatiya-konulluleri', 'ttkf-konulluleri', 'fovqelade-hallar-konulluleri',
  'metro-konulluleri', 'neqliyyat-konulluleri', 'mek-konulluleri', 'kardiologiya-konulluleri',
  'abseron-xizi-konulluleri', 'sumqayit-gencler-evi', 'iz-qoy-konulluleri', 'formula-1-konulluleri',
  'formula-1-marsallari', 'qlobal-baki-forumu-konulluleri', 'baki-marafonu-konulluleri', 'gimnastika-konulluleri',
  'affa-konulluleri', 'yarat-konulluleri', 'buz-arenasi-konulluleri', 'baki-zooparki-konulluleri', 'ecohub-konulluleri', 'aukaa-konulluleri',
];

export default async function handler(req, res) {
  if (!allowRead(req, res)) return;
  let rows = [];
  try {
    rows = await readPublicOpportunities({ select: 'id,updated_at', order: 'deadline.desc', limit: '5000' });
  } catch {
    console.error('sitemap: public data is unavailable');
  }
  const url = (loc, lastmod) => `  <url><loc>${loc}</loc>${lastmod ? `<lastmod>${lastmod.slice(0, 10)}</lastmod>` : ''}</url>`;
  const xml = [
    '<?xml version="1.0" encoding="UTF-8"?>',
    '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">',
    url(`${SITE}/`),
    url(`${SITE}/app`),
    url(`${SITE}/app/calendar`),
    url(`${SITE}/app/map`),
    url(`${SITE}/test`),
    url(`${SITE}/guides`),
    ...GUIDES.map((g) => url(`${SITE}/guides/${g}`)),
    url(`${SITE}/programs`),
    ...[...PROGRAMS, ...LOCAL].map((p) => url(`${SITE}/programs/${p}`)),
    ...rows.map((o) => url(`${SITE}/o/${o.id}`, o.updated_at)),
    '</urlset>',
  ].join('\n');
  res.setHeader('Content-Type', 'application/xml; charset=utf-8');
  res.setHeader('Cache-Control', 'public, max-age=0, s-maxage=3600, stale-while-revalidate=86400');
  res.status(200).send(req.method === 'HEAD' ? '' : xml);
}
