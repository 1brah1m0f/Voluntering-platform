import { test, mock } from 'node:test';
import assert from 'node:assert/strict';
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
const { answerFromList, inPlace, suggestions, understand } = await import('../src/app/chat/templates.ts');
const { openingsFor, volunteerType } = await import('../src/app/quiz.ts');
const { QUIZ_QUESTIONS, QUIZ_TYPES } = await import('../src/content/quiz.ts');

// The same day, openings and questions as in the app's tests (mobile/test), so both chats answer alike.
mock.timers.enable({ apis: ['Date'], now: new Date(2026, 11, 23, 12) });
const row = (id, title, deadline, more) => ({
  id, title, deadline, program: 'Erasmus+', organizer: 'Openly test', kind: 'training', country: 'İtaliya', city: 'Roma', is_online: false, interests: ['education'],
  start_date: null, end_date: null, costs: 'full', url: `https://example.org/${id}`, description: '', published: true, created_at: '2026-01-01T00:00:00Z', ...more,
});
const open = [
  row('b', 'Ekologiya üzrə gənclər mübadiləsi', '2026-12-26', { kind: 'youth_exchange', program: 'SALTO-Youth', country: 'Gürcüstan', city: 'Tbilisi', interests: ['environment', 'culture_arts'] }),
  row('a', 'Rəqəmsal gənclər işi üzrə təlim kursu', '2026-12-26', { start_date: '2027-02-01', end_date: '2027-02-09', interests: ['digital', 'education'] }),
  row('c', 'BMT Könüllüləri: tərcümə və redaktə', '2026-12-30', { kind: 'online', program: 'UN Volunteers', country: '', city: '', is_online: true, costs: 'none', interests: ['education'] }),
  row('d', 'Yay məktəbi üçün könüllü koordinator', '2027-01-20', { kind: 'volunteering', program: 'Pivotal Research', country: 'Azərbaycan', city: 'Bakı', costs: 'unknown', interests: ['inclusion'] }),
];
const ask = (question, more = {}) => answerFromList({ question, lang: 'az', open, ...more });
const saved = (o) => new Map(Object.entries(o).map(([id, x]) => [id, { opportunity_id: id, status: 'saved', ...x }]));

test('similar questions find the same openings', () => {
  for (const [questions, found] of [
    [['İtaliyada nə var?', 'italiyadan hansı fürsətlər var', 'Romada nəsə var?', 'Italiya'], ['a']],
    [['gurcustana getmek isteyirem', 'Gürcüstandan hansı fürsətlər var?', 'Tbilisi'], ['b']],
    [['Könüllülük proqramları', 'konulluluk var?', 'könülü olmaq istəyirəm'], ['d']],
    [['ekologiyaya aid mübadilə', 'təbiət'], ['b']],
    [['fevralda hansı təlimlər var', 'Fevral ayında nə var?'], ['a']],
    [['Pulsuz hansılardır?', 'Xərcləri tam qarşılananlar', 'ödənişsiz proqramlar', 'hansılar pulsuzdur'], ['b', 'a']],
    [['Pullu hansılardır?', 'ödənişli olanlar', 'öz hesabıma olanlar hansılardır, öz hesabına'], ['c']],
    [['Onlayn nə var?', 'evdən qoşula biləcəyim'], ['c']],
    [['Bu həftə nə bağlanır?', 'tezliklə bağlananlar', 'ən yaxın son tarix'], ['b', 'a', 'c']],
    [['BMT', 'tərcümə'], ['c']],
    [['Avropada nə var?'], ['a']],
    [['xaricdə nə var'], ['b', 'a']],
    [['Bakıda nə var?', 'Azərbaycanda nə var'], ['d']],
    [['Hansı fürsətlər var?', 'neçə fürsət var'], ['b', 'a', 'c', 'd']],
  ]) {
    for (const q of questions) {
      const reply = ask(q);
      assert.deepEqual(reply.ids, found, q);
      assert.equal(reply.sure, true, q);
    }
  }
  const young = ask('16 yaşım var').ids;
  assert.ok(young.includes('b') && !young.includes('a'));
});

test('understands questions in English', () => {
  for (const [q, found] of [
    ['What is there in Italy?', ['a']], ['Which are fully funded?', ['b', 'a']], ['What closes this week?', ['b', 'a', 'c']], ['anything online?', ['c']],
    ['training in February', ['a']], ['volunteering', ['d']], ['youth exchange about the environment', ['b']],
  ]) {
    const reply = ask(q, { lang: 'en' });
    assert.deepEqual(reply.ids, found, q);
    assert.doesNotMatch(reply.text, /fürsət|qalıb/, q);
  }
  assert.equal(ask('How do I write a motivation letter?', { lang: 'en' }).link.to, '/guides/motivation-letter');
  assert.equal(ask('What suits me?', { lang: 'en' }).ids.length, 1);
});

test('the words change each time, the facts do not', () => {
  for (const q of ['Bu həftə nə bağlanır?', 'İtaliyada nə var?', 'Neçə fürsət var?', 'Salam', 'Viza üçün nə lazımdır?']) {
    assert.ok(new Set([0, 1, 2, 3].map((turn) => ask(q, { turn }).text)).size > 1, q);
  }
  assert.deepEqual([...new Set([0, 1, 2].map((turn) => ask('İtaliyada nə var?', { turn }).ids.join()))], ['a']);
});

test('goes on from the last question', () => {
  const first = ask('Təlim kursları');
  assert.deepEqual(first.ids, ['a']);
  assert.deepEqual(ask('Bəs mübadilə?', { before: first.wish }).ids, ['b']);
  assert.deepEqual(ask('Bəs onlayn?', { before: ask('BMT').wish }).ids, ['c']);
  const week = ask('Bu həftə nə bağlanır?');
  assert.deepEqual(ask('başqa nə var', { before: week.wish, shown: ['b', 'a'] }).ids, ['c']);
  assert.match(ask('başqa', { before: week.wish, shown: ['b', 'a', 'c'] }).text, /başqası yoxdur/);
});

test('recommends what suits the person, and says why', () => {
  const profile = { interests: ['environment'], country: '', prefs: { birth_year: 2005 } };
  const reply = ask('Mənə nə uyğundur?', { profile });
  assert.deepEqual(reply.ids, ['b']);
  assert.match(reply.text, /Ekologiya üzrə gənclər mübadiləsi.*maraqlarına uyğundur/);
  assert.notDeepEqual(ask('Mənə nə uyğundur?', { profile, saved: saved({ b: {} }) }).ids, ['b']);
  assert.notDeepEqual(ask('mənə nə tövsiyə edirsən', { profile, shown: ['b'] }).ids, ['b']);
  assert.match(ask('Mənə nə uyğundur?').text, /Profilində maraqlarını seçsən/);
  assert.deepEqual(ask('İtaliyada mənə nə uyğundur?', { profile }).ids, ['a']);
});

test("knows the person's own list", () => {
  const reply = ask('Siyahımda nə var?', { saved: saved({ a: { checklist: ['cv'] }, c: { status: 'applied' } }) });
  assert.deepEqual(reply.ids, ['a', 'c']);
  assert.match(reply.text, /2 açıq fürsət.*1 müraciət edilib.*Qalan addımlar: 3/);
  assert.match(ask('nə saxlamışam').text, /Siyahın hələ boşdur/);
});

test('says when there is nothing, and shows the nearest', () => {
  const none = ask('İtaliyada könüllülük');
  assert.match(none.text, /Tam belə fürsət hazırda yoxdur \(italiyada, könüllülük\)/);
  assert.deepEqual(none.ids, ['a']);
  assert.match(ask('Yaponiyada nə var?').text, /Hazırda belə açıq fürsət yoxdur \(yaponiyada\)/);
  assert.equal(ask('Kvant fizikası çətindir?').sure, false);
});

test('knows how things work', () => {
  assert.equal(ask('Motivasiya məktubunu necə yazım?').link.to, '/guides/motivation-letter');
  assert.equal(ask('Viza üçün nə lazımdır?').link.to, '/guides/visa-documents');
  assert.equal(ask('Göndərən təşkilat nədir?').link.to, '/guides/sending-organisation');
  assert.match(ask('Erasmus+ nədir?').text, /gənclər və idman proqramı/);
  assert.match(ask('CV-də nələr olmalıdır?').text, /təhsilin/);
  assert.match(ask('Openly pulsuzdur?').text, /pulsuzdur/);
  assert.deepEqual(ask('Koordinator olmaq').ids, ['d']);
});

test('questions about the platform reach their prepared answers', () => {
  for (const [q, said, lang = 'az'] of [
    ['Haradan başlayım?', /profilində maraqlarını/], ['Müraciətimi necə göndərim?', /rəsmi keçiddən müraciət et/], ['AI limiti nə qədərdir?', /10 istifadə/],
    ['Profilimi doldurmaq istəyirəm', /Profil bölməsində/], ['How do I track saved opportunities?', /My list/, 'en'], ['How do I start?', /profile/, 'en'],
  ]) assert.match(ask(q, { lang }).text, said, q);
  // Nothing is made up for nonsense, and markup is only text.
  for (const q of ['', '   ', '123456', 'javascript', '<script>alert(1)</script>']) assert.equal(ask(q).sure, false, q);
});

test('suggests only what has an answer, and not always the same', () => {
  for (const lang of ['az', 'en']) {
    const seen = new Set();
    for (let turn = 0; turn < 12; turn++) {
      const list = suggestions(open, lang, { turn });
      assert.equal(new Set(list).size, list.length);
      list.slice(0, 3).forEach((s) => seen.add(s));
    }
    assert.ok(seen.size > 6);
    for (const q of suggestions(open, lang)) {
      const reply = ask(q, { lang });
      assert.equal(reply.sure, true, q);
      assert.doesNotMatch(reply.text, /yoxdur|Nothing/, q);
    }
  }
  assert.equal(suggestions([], 'az')[0], 'Motivasiya məktubunu necə yazım?');
});

test('names of places get the right ending', () => {
  assert.deepEqual(['Türkiyə', 'İtaliya', 'ABŞ', 'Polşa', 'Gürcüstan', 'İsveçrə'].map((c) => inPlace(c)), ['Türkiyədə', 'İtaliyada', 'ABŞ-da', 'Polşada', 'Gürcüstanda', 'İsveçrədə']);
  assert.equal(understand('Amerikadan hansı fürsətlər var').country, 'US');
});

test('the volunteer test leads to a type and its openings', () => {
  for (const q of QUIZ_QUESTIONS) assert.equal(q.answers.length, QUIZ_TYPES.length);
  assert.equal(volunteerType([0, 1, 1, 2, 3]).id, 'maker');
  assert.equal(volunteerType([4, 0, 4, 0, 1]).id, 'digital');
  assert.equal(openingsFor(QUIZ_TYPES[4], open)[0].id, 'c');
  assert.equal(openingsFor(QUIZ_TYPES[0], open)[0].id, 'b');
});
