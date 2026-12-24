import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { registerHooks } from 'node:module';

// The site's files leave out ".ts" in their imports; the bundler adds it, node needs to be told.
registerHooks({
  resolve(specifier, context, next) {
    try {
      return next(specifier, context);
    } catch (err) {
      if (specifier.startsWith('.') && err.code === 'ERR_MODULE_NOT_FOUND') return next(`${specifier}.ts`, context);
      throw err;
    }
  },
});
const { ageText, agesIn, detailsOf, statedAges } = await import('../src/app/details.ts');
const { ageFit, ageRange } = await import('../src/app/personal.ts');
const { answerFromList, localIn } = await import('../src/app/chat/templates.ts');
const { LOCAL_PROGRAMS, localDetails } = await import('../src/content/local.ts');
const { PROGRAM_PAGES } = await import('../src/content/programs.ts');
const { OPEN_ENDED, daysUntil, isOpenEnded } = await import('../src/app/util.ts');
const { render } = await import('../server/opportunity-page.js');
const { digestEmail } = await import('../jobs/emails.mjs');

// As scraper/local_programs.py writes it (its own test has the same text), and as in the app's tests.
const local = {
  id: 'local', title: 'Nümunə könüllüsü ol', program: 'Nümunə Könüllüləri', organizer: 'Nümunə təşkilat', kind: 'volunteering', country: 'Azərbaycan', city: 'Bakı', is_online: false,
  interests: ['environment'], deadline: OPEN_ENDED, start_date: null, end_date: null, costs: 'unknown', url: 'https://example.az/konullu', published: true, created_at: '2026-01-01T00:00:00Z',
  description: 'Könüllülər ağac əkir.\n\nMinimum şərtlər:\n• 14–35 yaş\n• Azərbaycan vətəndaşı\n\nSənədlər:\n• CV\n\nSeçim mərhələləri:\n1. Forma\n2. Müsahibə\n\nMəlumat 24 dekabr 2026 tarixində yoxlanılıb.',
};
const ask = (question, more = {}) => answerFromList({ question, lang: 'az', open: [local], ...more }).text;

test('the text gives back its lists', () => {
  const d = detailsOf(local.description);
  assert.equal(d.intro, 'Könüllülər ağac əkir.');
  assert.deepEqual(d.parts, [
    { title: 'Minimum şərtlər', items: ['14–35 yaş', 'Azərbaycan vətəndaşı'], numbered: false },
    { title: 'Sənədlər', items: ['CV'], numbered: false },
    { title: 'Seçim mərhələləri', items: ['Forma', 'Müsahibə'], numbered: true },
  ]);
  assert.match(d.note, /^Məlumat 24 dekabr/);
  // Other listings have no lists; a colon alone makes none.
  const plain = 'Təlim üç gün çəkir. Mövzular:\nliderlik və ünsiyyət\n\nYol xərci qaytarılır.';
  assert.deepEqual(detailsOf(plain), { intro: plain, parts: [], note: '' });
});

test('ages come from the requirements', () => {
  assert.deepEqual(statedAges(local.description), [14, 35]);
  assert.deepEqual(agesIn(['Ünsiyyət bacarığı', 'Ən azı 16 yaş']), [16, null]);
  assert.deepEqual(agesIn(['Həftədə ən azı 3 gün', '18-29 yaş']), [18, 29]);
  assert.equal(agesIn(['Ali təhsil']), null);
  assert.deepEqual(agesIn(['Ən çoxu 35 yaş']), [0, 35]);
  assert.deepEqual([[14, 35], [16, null], [0, 35]].map((r) => ageText(r)), ['14–35 yaş', '16+ yaş', '35 yaşadək']);
  assert.deepEqual(ageRange(local), [14, 35]);
  const year = new Date().getFullYear();
  assert.deepEqual([20, 12, 50].map((age) => ageFit(local, year - age)), ['ok', 'young', 'old']);
});

test('no deadline is said in words, never as a date', () => {
  assert.ok(isOpenEnded(OPEN_ENDED) && !isOpenEnded('2027-12-31'));
  assert.ok(daysUntil(OPEN_ENDED) > 9999);
  assert.equal(ask('Nümunə proqramının son tarixi nə vaxtdır?'), 'Son tarix yoxdur, istənilən vaxt müraciət edə bilərsən.');
  assert.equal(ask('Nümunə proqramının şərtləri nədir?'), 'Minimum şərtlər: 14–35 yaş; Azərbaycan vətəndaşı.');
  for (let turn = 0; turn < 4; turn++) {
    for (const q of ['Salam', 'Azərbaycanda nə var?', 'Mənə nə uyğundur?', 'Ekologiya üzrə nə var?']) assert.doesNotMatch(ask(q, { turn }), /2099|31 dekabr|gün (var|qalıb)/);
  }
  const html = render('<html><head><title>x</title></head><body><div id="root"></div></body></html>', local, 'local');
  assert.match(html, /Daimi qəbul/);
  assert.doesNotMatch(html, /2099/);
  const mail = digestEmail({ name: 'Aysel', items: [local], total: 1, today: '2026-12-24', site: 'https://example.org' });
  assert.match(mail.html, /Daimi qəbul/);
  assert.match(mail.text, /daimi qəbul/);
  assert.doesNotMatch(mail.html + mail.text, /2099|gün qaldı/);
});

test('every local programme has an address of its own and says what it asks for', () => {
  const taken = new Set(PROGRAM_PAGES.map((p) => p.slug));
  for (const p of LOCAL_PROGRAMS) {
    assert.ok(!taken.has(p.id), p.id);
    taken.add(p.id);
    assert.equal(localDetails(p).parts[0].title, 'Minimum şərtlər', p.id);
  }
});

test('the chat knows the local programmes by name, and by what people call them', () => {
  for (const p of LOCAL_PROGRAMS) for (const q of [p.name, `${p.name} şərtləri nədir?`]) assert.equal(localIn(q)?.id, p.id, q);
  for (const [q, id] of [
    ['DOST könüllüsü olmaq istəyirəm', 'genc-dost'], ['F1-də könüllü olmaq olar?', 'formula-1-konulluleri'], ['gömrükdə könüllü', 'konullu-gomrukcu'],
    ['Qızıl Ayparaya necə qoşulum?', 'qizil-aypara-konulluleri'], ['IDEA necədir?', 'idea-konulluleri'],
  ]) assert.equal(localIn(q)?.id, id, q);
  for (const q of ['Dostumla birlikdə könüllü ola bilərəm?', 'Yaxşı idea var?', 'Naxçıvanda nə var?', 'İdman üzrə könüllülük', 'Azərbaycanda nə var?']) assert.equal(localIn(q), undefined, q);
  const metro = answerFromList({ question: 'Metroda könüllü olmaq olar?', lang: 'az', open: [local] });
  assert.match(metro.text, /Qəbul hazırda bağlıdır\. .*17–29 yaş/);
  assert.equal(metro.link.to, '/programs/metro-konulluleri');
  assert.match(ask('Turizm könüllüləri'), /əvvəlcə dəqiqləşdir/);
});

test('the sitemap has the local programmes', () => {
  const sitemap = readFileSync(new URL('../api/sitemap.js', import.meta.url), 'utf8');
  const listed = sitemap.match(/const LOCAL = \[([^\]]*)\]/)[1].match(/[a-z0-9-]+/g);
  assert.deepEqual(listed.sort(), LOCAL_PROGRAMS.map((p) => p.id).sort());
});
