// Copies the texts and lists the app shares with the site from src/ to assets/content.json.
//   node mobile/tool/content.mjs            writes the file
//   node mobile/tool/content.mjs --check    fails when the file is out of date
import { readFileSync, writeFileSync } from 'node:fs';
import { GUIDES } from '../../src/content/guides.ts';
import { PROGRAM_PAGES } from '../../src/content/programs.ts';
import { answers } from '../../src/app/chat/answers.ts';
import { COUNTRY_COORDS } from '../../src/app/geo.ts';
import { FIELDS, LEVELS, ROADMAP } from '../../src/app/student/roadmap.ts';
import { COUNTRIES } from '../../src/app/taxonomy.ts';

const az = (names) => Object.fromEntries(Object.entries(names).map(([id, name]) => [id, name.az]));

// personal.ts imports other modules without extensions, which node can't follow, so its table is read as text.
const personal = readFileSync(new URL('../../src/app/personal.ts', import.meta.url), 'utf8');
const codes = Function(`return ${personal.match(/const ISO[^=]*= (\{[\s\S]*?\n\});/)[1]}`)();

const content = {
  // The guide about installing the site is of no use inside the app.
  guides: GUIDES.filter((g) => g.slug !== 'install-app').map(({ slug, minutes, kinds, links, text }) => ({
    slug, minutes, kinds, links, title: text.az.title, summary: text.az.summary,
    sections: text.az.sections.map(({ h, p }) => ({ h, p })),
  })),
  programs: PROGRAM_PAGES.map(({ slug, name, href, text }) => ({ slug, name, href, ...text.az })),
  answers: answers.map(({ id, keywords, question, answer, link }) => ({
    id, keywords, question: question.az, answer: answer.az, ...(link ? { to: link.to, label: link.label.az } : {}),
  })),
  roadmap: ROADMAP.az,
  fields: az(FIELDS),
  levels: az(LEVELS),
  countries: COUNTRIES,
  places: Object.fromEntries(Object.entries(COUNTRY_COORDS).map(([name, { lat, lng }]) => [name, [lat, lng, codes[name] ?? '']])),
};

const file = new URL('../assets/content.json', import.meta.url);
const text = `${JSON.stringify(content, null, 1)}\n`;
if (process.argv.includes('--check')) {
  if (readFileSync(file, 'utf8') !== text) {
    console.error('::error::mobile/assets/content.json is out of date: run node mobile/tool/content.mjs');
    process.exit(1);
  }
} else {
  writeFileSync(file, text);
}
