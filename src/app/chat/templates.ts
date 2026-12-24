import { GUIDES } from '../../content/guides.ts';
import { LOCAL_PROGRAMS, type LocalProgram } from '../../content/local.ts';
import { PROGRAM_PAGES } from '../../content/programs.ts';
import { prepItems } from '../checklist.ts';
import { plain } from '../filters.ts';
import { COUNTRY_COORDS } from '../geo.ts';
import { matchScore } from '../match.ts';
import { ageFit, ageRange, countryCode, durationDays, yearOf } from '../personal.ts';
import { COSTS, INTERESTS, KINDS, type InterestId } from '../taxonomy.ts';
import type { Costs, Kind, Opportunity, Profile, SavedItem } from '../types.ts';
import { REQUIREMENTS, ageText, requirementsOf, statedAges } from '../details.ts';
import { dayMonth, daysUntil, formatDate, formatRange, isOpenEnded } from '../util.ts';
import { answers } from './answers.ts';

// The chat of the site and of the app work alike (mobile/lib/data/chat.dart). Each kind of question has
// a template; similar questions reach the same one, and the words, the openings and the numbers in the
// answer come from the current list, so they change with it. No AI, no waiting, no account.

export type Lang = 'az' | 'en';

/** What a question asks for. */
export interface Wish {
  /** ISO code, so "Italy" and "İtaliya" are the same. */
  country?: string;
  city?: string;
  region?: 'europe' | 'abroad';
  kind?: Kind;
  topic?: InterestId;
  program?: string;
  month?: number;
  age?: number;
  online?: boolean;
  funded?: boolean;
  /** Not everything is covered. */
  paid?: boolean;
  soon?: boolean;
  /** Added in the last two weeks. */
  fresh?: boolean;
  length?: 'short' | 'long';
}

const placed = (w: Wish) => !!(w.country || w.city || w.region || w.online);
const isEmpty = (w: Wish) => !placed(w) && !(w.kind || w.topic || w.program || w.month || w.age || w.funded || w.paid || w.soon || w.fresh || w.length);

/** `a`, changed by what was said later. */
function changed(a: Wish, b: Wish): Wish {
  const place = placed(b) ? b : a;
  return {
    country: place.country, city: place.city, region: place.region, online: place.online,
    kind: b.kind ?? a.kind, topic: b.topic ?? a.topic, program: b.program ?? a.program, month: b.month ?? a.month, age: b.age ?? a.age,
    funded: b.funded || (a.funded && !b.paid), paid: b.paid || (a.paid && !b.funded), soon: b.soon || a.soon, fresh: b.fresh || a.fresh, length: b.length ?? a.length,
  };
}

const DROP = { place: ['country', 'city', 'region', 'online'], time: ['soon', 'fresh', 'length'], money: ['funded', 'paid'], month: ['month'], topic: ['topic'], kind: ['kind'] } as const;
function without(w: Wish, ...parts: (keyof typeof DROP)[]): Wish {
  const out = { ...w };
  for (const p of parts) for (const key of DROP[p]) delete out[key];
  return out;
}

const createdDaysAgo = (o: Opportunity) => Math.floor((Date.now() - new Date(o.created_at).getTime()) / 86_400_000);

function fits(w: Wish, o: Opportunity): boolean {
  const code = countryCode(o.country);
  const days = durationDays(o);
  // A programme without a deadline belongs to no month.
  const start = o.start_date ?? (isOpenEnded(o.deadline) ? '' : o.deadline);
  return (
    (!w.country || (code === w.country && !o.is_online)) &&
    (!w.city || plain(o.city) === w.city) &&
    (!w.region || (!o.is_online && !!o.country && code !== 'AZ' && (w.region === 'abroad' || EUROPE.has(code)))) &&
    (!w.kind || o.kind === w.kind) &&
    (!w.topic || o.interests.includes(w.topic)) &&
    (!w.program || o.program === w.program) &&
    (!w.month || Number(start.slice(5, 7)) === w.month) &&
    (!w.age || [null, 'ok'].includes(ageFit(o, yearOf(o) - w.age))) &&
    (!w.online || o.is_online) &&
    (!w.funded || o.costs === 'full') &&
    (!w.paid || o.costs === 'none' || o.costs === 'partial') &&
    (!w.soon || daysUntil(o.deadline) <= 7) &&
    (!w.fresh || createdDaysAgo(o) < 14) &&
    (!w.length || (days !== null && (w.length === 'short' ? days <= 21 : days >= 45)))
  );
}

/** "Türkiyədə", "Polşada", "ABŞ-da": the last vowel decides the ending. */
export function inPlace(name: string, lang: Lang = 'az'): string {
  if (lang === 'en') return `in ${name}`;
  if (name.length <= 4 && name === name.toUpperCase()) return `${name}-da`;
  const last = name.toLocaleLowerCase('az').match(/[aıouəeiöü]/g)?.at(-1) ?? 'e';
  return `${name}${'aıou'.includes(last) ? 'da' : 'də'}`;
}

const EUROPE = new Set(['AL', 'AD', 'AT', 'BE', 'BA', 'BG', 'HR', 'CY', 'CZ', 'DK', 'EE', 'FI', 'FR', 'DE', 'GR', 'HU', 'IS', 'IE', 'IT', 'XK', 'LV', 'LI', 'LT', 'LU', 'MT', 'MD', 'MC', 'ME', 'NL', 'MK', 'NO', 'PL', 'PT', 'RO', 'RS', 'SK', 'SI', 'ES', 'SE', 'CH', 'UA', 'GB', 'BY', 'SM']);

// Beginnings of words, because Azerbaijani adds its endings to them. Without marks, as `plain` writes.
const KIND_WORDS: Partial<Record<Kind, string[]>> = {
  volunteering: ['konullu', 'volunteer'],
  training: ['telim', 'trening', 'training', 'kurs', 'course'],
  youth_exchange: ['mubadil', 'exchange'],
  seminar: ['seminar', 'konfrans', 'forum', 'sammit', 'summit', 'conference'],
};
const TOPIC_WORDS: Record<InterestId, string[]> = {
  environment: ['ekolog', 'etraf', 'iqlim', 'tebiet', 'yasil', 'environment', 'climate', 'ecolog'],
  education: ['tehsil', 'muellim', 'pedaqoj', 'education', 'teaching'],
  human_rights: ['huquq', 'human rights'],
  culture_arts: ['medeniy', 'incesenet', 'musiqi', 'teatr', 'foto', 'kino', 'culture', 'art ', 'music'],
  sports: ['idman', 'futbol', 'sport'],
  digital: ['reqemsal', 'texnolog', 'proqramlasdir', 'komputer', 'digital', 'technolog'],
  inclusion: ['inkluz', 'elil', 'inclusi'],
  health: ['saglaml', 'tibb', 'psixolo', 'health'],
  entrepreneurship: ['sahibkar', 'biznes', 'startap', 'startup', 'business', 'entrepreneur'],
  peace: ['sulh', 'dialoq', 'peace', 'dialogue'],
};
const PROGRAM_WORDS: Record<string, string[]> = {
  'Erasmus+': ['erasmus'],
  'European Solidarity Corps': ['solidarity', 'esc', 'hemreylik'],
  'SALTO-Youth': ['salto'],
  'UN Volunteers': ['bmt', 'unv'],
  'ASAN Könüllüləri': ['asan'],
};
/** Other names people use for a country. */
const COUNTRY_WORDS: Record<string, string[]> = { US: ['amerika', 'usa', 'america'], GB: ['ingiltere', 'britaniya', 'london', 'britain', 'england'], KR: ['koreya', 'korea'], AE: ['dubay', 'emirlik', 'dubai'], AZ: ['baki', 'yerli', 'baku'] };
const ENDINGS = 'n?(da|de|dan|den|daki|deki|a|e|ya|ye|i|u|in|un|nin|nun|li|lu|dir|dur|la|le)?';
const MONTHS = Array.from({ length: 12 }, (_, i) => `2000-${String(i + 1).padStart(2, '0')}-01`);
const EN_MONTHS = ['january', 'february', 'march', 'april', 'may', 'june', 'july', 'august', 'september', 'october', 'november', 'december'];
const monthName = (m: number, lang: Lang) => (lang === 'az' ? dayMonth(MONTHS[m - 1], 'az')[1] : EN_MONTHS[m - 1][0].toUpperCase() + EN_MONTHS[m - 1].slice(1));

const wordsOf = (text: string) => plain(text).split(/[^a-z0-9]+/).filter(Boolean);

function distance(a: string, b: string): number {
  let row = Array.from({ length: b.length + 1 }, (_, i) => i);
  for (let i = 1; i <= a.length; i++) {
    const next = [i];
    for (let j = 1; j <= b.length; j++) next.push(Math.min(next[j - 1] + 1, row[j] + 1, row[j - 1] + (a[i - 1] === b[j - 1] ? 0 : 1)));
    row = next;
  }
  return row[b.length];
}

/** Whether a word begins so. Longer ones may have one wrong letter: "mubadele", "konulu". */
function begins(word: string, beginning: string): boolean {
  if (word.startsWith(beginning)) return true;
  if (beginning.length < 6 || word.length < beginning.length - 1 || word[0] !== beginning[0]) return false;
  return [beginning.length - 1, beginning.length, beginning.length + 1].some((n) => n <= word.length && distance(word.slice(0, n), beginning) <= 1);
}

/** A beginning of several words has to stand in the question as it is. */
const has = (words: string[], beginnings: string[]) => beginnings.some((b) => (b.includes(' ') ? ` ${words.join(' ')} `.includes(` ${b}`) : words.some((w) => begins(w, b))));

/** Reads the conditions out of a question. `cities` are the ones the openings are in. */
export function understand(text: string, cities: string[] = []): Wish {
  const words = wordsOf(text);
  const all = words.join(' ');
  const pick = <K extends string>(from: Partial<Record<K, string[]>>) => (Object.keys(from) as K[]).find((k) => has(words, from[k]!));
  const named = (name: string) => new RegExp(`\\b${wordsOf(name).join(' ')}${ENDINGS}\\b`).test(all);
  // "may" is also an English verb, so that month is read in Azerbaijani questions and after "in".
  const month = MONTHS.findIndex((_, i) => words.some((w, at) => (new RegExp(`^${plain(monthName(i + 1, 'az'))}${ENDINGS}$`).test(w) && !(w === 'may' && words[at - 1] === 'i')) || w === EN_MONTHS[i])) + 1;
  const age = all.match(/\b([1-6]\d) ?(?:yas|years old)/) ?? all.match(/\bage ([1-6]\d)\b/);
  const free = has(words, ['pulsuz', 'odenissiz', 'havayi', 'qarsilan', 'maliyyeles', 'free', 'funded', 'covered']) || (has(words, ['xerc']) && !has(words, ['oz']));
  const place = Object.keys(COUNTRY_COORDS).find(named);
  const on = (yes: boolean) => yes || undefined;
  return {
    country: place ? countryCode(place) : pick(COUNTRY_WORDS),
    city: cities.map(plain).find((c) => c.length > 2 && named(c)),
    region: has(words, ['avropa', 'europe', 'sengen', 'schengen']) ? 'europe' : has(words, ['xaric', 'olkeden kenar', 'abroad']) ? 'abroad' : undefined,
    kind: pick(KIND_WORDS),
    topic: pick(TOPIC_WORDS),
    program: pick(PROGRAM_WORDS),
    month: month || undefined,
    age: age ? Number(age[1]) : undefined,
    online: on(has(words, ['onlayn', 'online', 'evden', 'mesafeden', 'from home'])),
    funded: on(free),
    paid: on(!free && (has(words, ['pullu', 'odenisli', 'odenmeli', 'self funded']) || all.includes('oz hesabina') || all.includes('oz xerc'))),
    soon: on(has(words, ['tezlikle', 'baglan', 'tecili', 'closing', 'closes']) || ['bu hefte', 'son gun', '7 gun', 'en yaxin', 'this week'].some((x) => all.includes(x))),
    fresh: on(has(words, ['yeni', 'teze', 'new']) || all.includes('son elave')),
    length: has(words, ['qisa', 'short']) ? 'short' : has(words, ['uzun', 'ayliq', 'long']) ? 'long' : undefined,
  };
}

const lower = (s: string) => s.toLocaleLowerCase('az');
const lowerIn = (s: string, lang: Lang) => (lang === 'az' ? lower(s) : s.toLowerCase());
const upperFirst = (s: string, lang: Lang) => (lang === 'az' ? s.charAt(0).toLocaleUpperCase('az') : s.charAt(0).toUpperCase()) + s.slice(1);

const T = {
  az: {
    online: 'Onlayn', europe: 'Avropada', abroad: 'Xaricdə',
    years: (n: number) => `${n} yaş`, short: '3 həftəyə qədər', long: 'uzunmüddətli', funded: 'xərclər tam qarşılanır', paid: 'xərcin hamısı qarşılanmır', soon: '7 gün içində bağlanır', fresh: 'son 2 həftədə əlavə olunub',
    left: (d: number) => (d > 9999 ? 'qəbul daimidir' : d === 0 ? 'bu gün bitir' : d === 1 ? 'sabah bitir' : `${d} gün qalıb`),
    source: 'Cavab fürsətlər siyahısından hazırlanıb',
    hiEmpty: 'Salam! Hazırda açıq fürsət yoxdur, yenisi çıxan kimi burada görəcəksən.',
    hi: (n: number, title: string, left: string) => [`Salam! Bu gün ${n} açıq fürsət var. Ən tez bağlanan “${title}”, ${left}.`, 'Salam! Hara getmək istəyirsən? Ölkəni, mövzunu və ya ayı yaz, tapım.', 'Salam! İstəsən, sənə uyğun olanı mən seçim. “Mənə nə uyğundur?” yaz.'],
    thanks: ['Dəyməz! Uğurlar.', 'Buyur. Başqa sualın olsa, yaz.', 'Həmişə! Müraciəti son günə saxlama.'],
    who: (n: number) => `Openly-dəki ${n} açıq fürsəti tanıyıram: ölkəyə, mövzuya, aya, yaşa və xərclərə görə tapıram, sənə uyğun olanı seçirəm. Müraciət, məktub və viza barədə də kömək edirəm.`,
    localClosed: 'Qəbul hazırda bağlıdır.',
    localCheck: 'İndi könüllü götürüb-götürmədiklərini əvvəlcə dəqiqləşdir.',
    programOpen: (n: number) => (n ? `Hazırda ${n} açıq fürsəti var.` : 'Hazırda bu proqramda açıq fürsət yoxdur.'),
    more: 'Bunlar da var:', noMore: 'Bu şərtə uyğun başqası yoxdur. Şərti dəyiş, yenidən baxım.',
    noPaid: 'Xərci öz üzərinə düşən açıq fürsət yoxdur.', unknownCosts: (n: number) => ` Amma ${n} elanda xərclər yazılmayıb, rəsmi səhifədə yoxla:`,
    near: (asked: string) => `Tam belə fürsət hazırda yoxdur (${asked}). Ən yaxın olanlar:`,
    nothing: (asked: string) => [`Hazırda belə açıq fürsət yoxdur (${asked}). Yeniləri hər gün yoxlanılır.`, `Hazırda belə açıq fürsət yoxdur (${asked}). Axtarışı “Fürsətlər” səhifəsində yadda saxla, yenisini görəcəksən.`],
    byWords: 'Bu sözlərə görə tapdıqlarım:',
    lost: ['Bunu fürsətlərin arasında tapmadım. Ölkə, mövzu, proqram və ya ay yaz, məsələn: “Fevralda İtaliyada təlim”.', 'Bu suala hazır cavabım yoxdur. “Türkiyədə nə var?” və ya “Pulsuz hansılardır?” kimi yaz, tapım.'],
    listEmpty: 'Siyahın hələ boşdur.', counts: { saved: 'saxlanılıb', applied: 'müraciət edilib', accepted: 'qəbul olunub' },
    list: (n: number, parts: string) => `Siyahında ${n} açıq fürsət var: ${parts}.`,
    listNext: (title: string, left: string, steps: number) => ` Ən yaxını “${title}”, ${left}. ${steps ? `Qalan addımlar: ${steps}.` : 'Hazırsan, müraciət et.'}`,
    one: (where: string, about: string, title: string, facts: string) => [`${where ? `${where} bir` : 'Bir'} fürsət var${about ? ` (${about})` : ''}: “${title}”. ${facts}`, `“${title}” uyğun gəlir. ${facts}`],
    many: (where: string, n: number, about: string, first: { date: string; left: string; title: string }, funded: number) => {
      const [w, a] = [where ? `${where} ` : '', about ? ` (${about})` : ''];
      if (!first.date) return [`${w}${n} açıq fürsət var${a}. Hamısına istənilən vaxt müraciət etmək olar.`, `${w}${n} fürsət tapdım${a}. Son tarix yoxdur, qəbul daimidir.`];
      return [`${w}${n} açıq fürsət var${a}. İlk son tarix ${first.date}, ${first.left}.`, `${w}${n} fürsət tapdım${a}. Ən tez bağlanan “${first.title}”, ${first.left}.`, `${w}${n} fürsət var${a}. ${funded === 0 || funded === n ? `Əvvəl “${first.title}” elanına bax, ${first.left}.` : `Onlardan ${funded} fürsətin xərcləri tam qarşılanır.`}`];
    },
    four: ' İlk 4-ü göstərirəm, qalanı üçün “başqa” yaz.',
    numbers: (n: number, kinds: string, funded: number, places: string) => [`Hazırda ${n} açıq fürsət var. Növləri: ${kinds}.`, `Hazırda ${n} açıq fürsət var, onlardan ${funded} fürsətin xərcləri tam qarşılanır.`, `Hazırda ${n} açıq fürsət var. Yerlər: ${places}.`],
    none: 'Hazırda açıq fürsət yoxdur.', onlinePlace: 'onlayn',
    summary: (where: string, costs: string, date: string, left: string) => `${where ? `${where}. ` : ''}Xərclər: ${costs}. ${date ? `Son tarix ${date}, ${left}.` : 'Son tarix yoxdur, istənilən vaxt müraciət edə bilərsən.'}`,
    suits: (name: string, why: string) => [`${name} sənə uyğundur${why ? `: ${why}` : ''}.`, `Mən ${name} seçərdim${why ? `, çünki ${why}` : ''}.`, `Buna bax: ${name}.${why ? ` Səbəb: ${why}.` : ''}`],
    suitsEnd: (date: string, personal: boolean) => ` ${date ? `Son tarix ${date}.` : 'Qəbul daimidir.'}${personal ? '' : ' Profilində maraqlarını seçsən, daha dəqiq deyərəm.'}`,
    why: { interests: 'maraqlarına uyğundur', funded: 'xərclər tam qarşılanır', destination: (c: string) => `${c} sənin seçdiyin ölkədir`, home: 'evdən qoşulursan', time: (d: number) => `hazırlaşmağa ${d} gün var` },
    ask: { me: 'Mənə nə uyğundur?', place: (c: string) => `${inPlace(c)} hansı fürsətlər var?`, free: 'Pulsuz hansılardır?', week: 'Bu həftə nə bağlanır?', online: 'Onlayn nə var?', paid: 'Pullu hansılardır?', kind: (k: string) => `${k} var?`, month: (m: string) => `${m} ayında nə var?`, fresh: 'Yeni nə əlavə olunub?', list: 'Siyahımda nə var?', letter: 'Motivasiya məktubunu necə yazım?', visa: 'Viza üçün nə lazımdır?' },
  },
  en: {
    online: 'Online', europe: 'In Europe', abroad: 'Abroad',
    years: (n: number) => `age ${n}`, short: 'up to 3 weeks', long: 'long-term', funded: 'fully funded', paid: 'not everything covered', soon: 'closing within 7 days', fresh: 'added in the last 2 weeks',
    left: (d: number) => (d > 9999 ? 'always open' : d === 0 ? 'closes today' : d === 1 ? 'closes tomorrow' : `${d} days left`),
    source: 'Answered from the list of opportunities',
    hiEmpty: 'Hi! Nothing is open right now. New ones will show up here.',
    hi: (n: number, title: string, left: string) => [`Hi! ${n} opportunities are open today. The first to close is “${title}”, ${left}.`, 'Hi! Where would you like to go? Name a country, a topic or a month.', 'Hi! I can pick one for you. Ask “What suits me?”'],
    thanks: ['You’re welcome. Good luck!', 'Any time. Ask if anything else comes up.', 'Glad to help. Don’t leave the application for the last day.'],
    who: (n: number) => `I know the ${n} open opportunities on Openly: I can find them by country, topic, month, age and costs, and pick the one that suits you. I can also help with applications, letters and visas.`,
    localClosed: 'It takes nobody at the moment.',
    localCheck: 'Ask them first whether they take volunteers now.',
    programOpen: (n: number) => (n ? `${n} open now.` : 'Nothing is open in this programme now.'),
    more: 'There are also these:', noMore: 'Nothing else fits that. Change a condition and I’ll look again.',
    noPaid: 'There is nothing open that you would have to pay for.', unknownCosts: (n: number) => ` ${n} listings don’t state the costs, so check the official page:`,
    near: (asked: string) => `Nothing exactly like that is open (${asked}). The closest ones:`,
    nothing: (asked: string) => [`Nothing like that is open now (${asked}). New ones are checked every day.`, `Nothing like that is open now (${asked}). Save the search on the list page to see new ones.`],
    byWords: 'What I found for these words:',
    lost: ['I couldn’t find that among the opportunities. Name a country, topic, programme or month, for example “training in Italy in February”.', 'I have no ready answer for that. Try “What is there in Turkey?” or “Which are fully funded?”'],
    listEmpty: 'Your list is still empty.', counts: { saved: 'saved', applied: 'applied', accepted: 'accepted' },
    list: (n: number, parts: string) => `${n} open on your list: ${parts}.`,
    listNext: (title: string, left: string, steps: number) => ` The nearest is “${title}”, ${left}. ${steps ? `Steps left: ${steps}.` : 'You are ready to apply.'}`,
    one: (where: string, about: string, title: string, facts: string) => [`One opportunity ${where}${about ? ` (${about})` : ''}: “${title}”. ${facts}`.replace('  ', ' '), `“${title}” fits. ${facts}`],
    many: (where: string, n: number, about: string, first: { date: string; left: string; title: string }, funded: number) => {
      const [w, a] = [where ? ` ${where}` : '', about ? ` (${about})` : ''];
      if (!first.date) return [`${n} are open${w}${a}. You can apply to all of them at any time.`, `I found ${n}${w}${a}. They have no deadline.`];
      return [`${n} are open${w}${a}. The first deadline is ${first.date}, ${first.left}.`, `I found ${n}${w}${a}. The first to close is “${first.title}”, ${first.left}.`, `${n} are open${w}${a}. ${funded === 0 || funded === n ? `Start with “${first.title}”, ${first.left}.` : `${funded} of them are fully funded.`}`];
    },
    four: ' Showing the first 4; type “more” for the rest.',
    numbers: (n: number, kinds: string, funded: number, places: string) => [`${n} opportunities are open: ${kinds}.`, `${n} opportunities are open, ${funded} of them fully funded.`, `${n} opportunities are open. Places: ${places}.`],
    none: 'Nothing is open right now.', onlinePlace: 'online',
    summary: (where: string, costs: string, date: string, left: string) => `${where ? `${where}. ` : ''}Costs: ${costs}. ${date ? `Deadline ${date}, ${left}.` : 'There is no deadline, you can apply at any time.'}`,
    suits: (name: string, why: string) => [`${name} suits you${why ? `: ${why}` : ''}.`, `I would pick ${name}${why ? `, because ${why}` : ''}.`, `Look at ${name}.${why ? ` Why: ${why}.` : ''}`],
    suitsEnd: (date: string, personal: boolean) => ` ${date ? `Deadline ${date}.` : 'It is always open.'}${personal ? '' : ' Pick your interests in your profile and I can be more exact.'}`,
    why: { interests: 'it matches your interests', funded: 'costs are fully covered', destination: (c: string) => `${c} is on your wish list`, home: 'you join from home', time: (d: number) => `there are ${d} days to prepare` },
    ask: { me: 'What suits me?', place: (c: string) => `What is there in ${c}?`, free: 'Which are fully funded?', week: 'What closes this week?', online: 'What is there online?', paid: 'Which are self funded?', kind: (k: string) => `Any ${k.toLowerCase()}?`, month: (m: string) => `What is there in ${m}?`, fresh: 'What is new?', list: 'What is on my list?', letter: 'How do I write a motivation letter?', visa: 'What do I need for a visa?' },
  },
};

export interface Asked {
  question: string;
  lang: Lang;
  /** Open ones, by deadline. */
  open: Opportunity[];
  saved?: Map<string, SavedItem>;
  profile?: Profile | null;
  /** What the last question asked for, and what was shown since the conversation began. */
  before?: Wish;
  shown?: string[];
  /** Counts the answers, so the same question isn't answered with the same words. */
  turn?: number;
}

export interface Reply {
  text: string;
  /** Openings shown under the answer. */
  ids: string[];
  /** Questions to ask next. */
  next: string[];
  /** A page to read on. */
  link?: { to: string; label: string };
  source: string;
  wish: Wish;
  /** False when no template fits; then the AI is asked, if there is one. */
  sure: boolean;
}

const COMMON = ['furset', 'proqram', 'goster', 'hansi', 'haqqi', 'barede', 'istey', 'lazim', 'olan', 'olur', 'acig', 'aciq', 'meni', 'mene', 'menim', 'varmi', 'necedir', 'edim', 'gedim', 'getmek', 'elan', 'indi', 'hazir', 'bugun', 'melumat', 'muraciet', 'tarix', 'ucun', 'mumkun', 'gore', 'yaxsi', 'what', 'which', 'there', 'about', 'have', 'opportunit', 'show', 'find', 'with', 'want', 'does', 'that', 'this', 'from', 'open', 'apply', 'date'];
const TITLE_WORDS = new Set(['youth', 'work', 'program', 'programme', 'project', 'course', 'international', 'months', 'volunteers', 'online']);

/** Empty when there is no deadline. */
const dateOf = (o: Opportunity, lang: Lang) => (isOpenEnded(o.deadline) ? '' : dayMonth(o.deadline, lang).join(' '));
const pick = <V>(list: V[], turn = 0): V => list[turn % list.length];
const short = (text: string) => {
  if (text.length <= 320) return text;
  const end = text.lastIndexOf('. ', 320);
  return end > 80 ? text.slice(0, end + 1) : `${text.slice(0, text.lastIndexOf(' ', 300))}…`;
};

function where(w: Wish, lang: Lang): string {
  const t = T[lang];
  if (w.online) return lang === 'az' ? t.online : 'online';
  if (w.city) return inPlace(w.city.charAt(0).toUpperCase() + w.city.slice(1), lang);
  if (w.country) return inPlace(Object.keys(COUNTRY_COORDS).filter((c) => countryCode(c) === w.country)[lang === 'az' ? 'shift' : 'pop']() ?? '', lang);
  if (w.region) return lang === 'az' ? t[w.region] : t[w.region].toLowerCase();
  return '';
}

/** The conditions besides the place: "təlim kursu, xərclər tam qarşılanır". */
function about(w: Wish, lang: Lang): string {
  const t = T[lang];
  return [
    w.program, w.kind && lowerIn(KINDS[w.kind][lang], lang), w.topic && lowerIn(INTERESTS[w.topic][lang], lang), w.month && monthName(w.month, lang), w.age && t.years(w.age),
    w.length && t[w.length], w.funded && t.funded, w.paid && t.paid, w.soon && t.soon, w.fresh && t.fresh,
  ].filter(Boolean).join(', ');
}

function summary(o: Opportunity, lang: Lang): string {
  const place = o.is_online ? T[lang].online : [o.city, o.country].filter(Boolean).join(', ');
  return T[lang].summary([place, formatRange(o.start_date, o.end_date, lang)].filter(Boolean).join(', '), lowerIn(COSTS[o.costs][lang], lang), dateOf(o, lang), T[lang].left(daysUntil(o.deadline)));
}

/** The next best things when nothing fits all conditions, the least important condition dropped first. */
function wider(w: Wish): Wish[] {
  return [
    without(w, 'month', 'time'), without(w, 'month', 'time', 'money'), without(w, 'month', 'time', 'money', 'topic'),
    ...(placed(w) ? [without(w, 'month', 'time', 'money', 'topic', 'kind')] : []),
    ...(w.kind || w.topic ? [without(w, 'month', 'time', 'money', 'place')] : []),
  ].filter((x) => placed(x) || x.kind || x.topic || x.program || x.funded);
}

/** Openings the question names by a word of their title that says which one is meant. */
function namedIn(words: string[], open: Opportunity[]): Opportunity[] {
  const known = (w: string) =>
    w.length < 5 || TITLE_WORDS.has(w) || /^\d+$/.test(w) || COMMON.some((c) => w.startsWith(c)) ||
    [...Object.values(KIND_WORDS), ...Object.values(TOPIC_WORDS), ...Object.values(PROGRAM_WORDS)].flat().some((b) => w.startsWith(b)) ||
    MONTHS.some((_, i) => w.startsWith(plain(monthName(i + 1, 'az'))) || w === EN_MONTHS[i]);
  const asked = words.filter((w) => !known(w));
  if (!asked.length) return [];
  const found = open.filter((o) => wordsOf(o.title).filter((t) => !known(t)).some((t) => asked.some((w) => w.startsWith(t) || (w.length >= 6 && t.startsWith(w)))));
  return found.length <= 3 ? found : [];
}

/** Words that many programmes have in their names. */
const NAME_WORDS = /^(konullu|azerbaycan|proqram|cemiyyet|ittifaq|birliy|teskilat|layihe|merkez|fond|inkisaf|gencl|ve$)/;

/**
 * The local programme that a question names, also one that takes nobody now: "ASAN könüllüsü necə olum?".
 * Short names are also everyday words (dost, yarat), so those need "könüllü" next to them, or capitals.
 */
export function localIn(question: string): LocalProgram | undefined {
  const words = wordsOf(question);
  const volunteer = words.some((w) => w.startsWith('konullu'));
  const split = (name: string) => name.split(/[^\p{L}\d]+/u).filter(Boolean);
  // With or without an ending, which is short after a short word: "dosta", but not "dostlarım".
  const is = (word: string | undefined, n: string) => !!word?.startsWith(n) && (n.length > 4 || word.length <= n.length + 2);
  const sure = (n: string) =>
    plain(n).length > 5 || volunteer || (n === n.toLocaleUpperCase('az') && new RegExp(`(^|[^\\p{L}])${n}(?![\\p{Lu}])`, 'u').test(question));
  const size = (names: string[]) => names.join('').length;
  /** How much of the question is the name of this programme. */
  const match = (p: LocalProgram) => {
    const own = split(p.name).filter((n) => !NAME_WORDS.test(plain(n)));
    const phrases = [p.name, ...p.aka].map(split).filter((names) => {
      const inOrder = words.some((_, i) => names.every((n, k) => is(words[i + k], plain(n))));
      return inOrder && (names.length > 1 || sure(names[0]));
    });
    return Math.max(0, own.every((n) => sure(n) && words.some((w) => is(w, plain(n)))) ? size(own) : 0, ...phrases.map(size));
  };
  const [best] = LOCAL_PROGRAMS.map((p) => ({ p, n: match(p) })).sort((x, y) => y.n - x.n);
  return best?.n ? best.p : undefined;
}

/** The best one for the person now, and why. Those on the list or already shown are left out. */
export function recommend(q: Asked, from = q.open): { item: Opportunity; text: string } | null {
  const { profile: p, lang, turn = 0 } = q;
  const t = T[lang];
  const shown = q.shown ?? [];
  const personal = !!p && !!(p.interests.length || p.prefs?.kinds?.length || p.prefs?.destinations?.length);
  const score = (o: Opportunity) => {
    const days = daysUntil(o.deadline);
    // Enough time to prepare, but not far away.
    return (days < 2 ? -30 : days <= 45 ? 15 : 5) + (personal ? matchScore(o, p!).score : (o.costs === 'full' ? 40 : 0) + (o.is_online ? 5 : 0));
  };
  const all = from.filter((o) => !['young', 'old'].includes(ageFit(o, p?.prefs?.birth_year) ?? '') && !q.saved?.has(o.id));
  let list = all.filter((o) => !shown.includes(o.id));
  if (!list.length) list = all;
  if (!list.length) return null;
  list = [...list].sort((a, b) => score(b) - score(a) || a.deadline.localeCompare(b.deadline));
  // The first ones take turns.
  const best = list[shown.length ? 0 : turn % Math.min(3, list.length)];
  const reasons = personal ? matchScore(best, p!).reasons : [];
  const days = daysUntil(best.deadline);
  const why = [
    reasons.includes('interests') && t.why.interests, best.costs === 'full' && t.why.funded, reasons.includes('destination') && t.why.destination(best.country),
    best.is_online && t.why.home, days > 7 && days < 9999 && t.why.time(days),
  ].filter(Boolean).slice(0, 3).join(', ');
  return { item: best, text: pick(t.suits(`“${best.title}”`, why), turn) + t.suitsEnd(dateOf(best, lang), personal) };
}

/** How many there are, looked at from another side each time. */
function numbers(q: Asked): string {
  const t = T[q.lang];
  if (!q.open.length) return t.none;
  const top = (names: string[]) => {
    const counts = new Map<string, number>();
    for (const n of names) counts.set(n, (counts.get(n) ?? 0) + 1);
    return [...counts].sort((a, b) => b[1] - a[1]).slice(0, 3).map(([n, c]) => `${n} (${c})`).join(', ');
  };
  return pick(t.numbers(q.open.length, top(q.open.map((o) => lowerIn(KINDS[o.kind][q.lang], q.lang))), q.open.filter((o) => o.costs === 'full').length, top(q.open.map((o) => (o.is_online ? t.onlinePlace : o.country)))), q.turn);
}

/** The answer to a question about one opening; null when it asks for something else. */
function factOf(o: Opportunity, words: string[], lang: Lang): string | null {
  const az = lang === 'az';
  const ages = ageRange(o);
  if (has(words, ['xerc', 'pul', 'odenis', 'maliyye', 'qiymet', 'cost', 'money', 'funded', 'price'])) return summary(o, lang);
  if (has(words, ['yas', 'age']) && !has(words, ['yasay'])) {
    if (!ages) return az ? 'Yaş həddi elanda ayrıca göstərilməyib. Rəsmi səhifədə yoxla.' : 'The listing gives no age limit. Check the official page.';
    if (statedAges(o.description)) return az ? `Elanda yaş həddi: ${ageText(ages)}.` : `The listing says: ${ageText(ages, 'en')}.`;
    const range = ages[1] === null ? `${ages[0]}+` : `${ages[0]}–${ages[1]}`;
    return az ? `Bu növ proqramlar adətən ${range} yaş üçündür. Dəqiq şərt rəsmi səhifədədir.` : `Programmes of this kind are usually for ages ${range}. The exact rule is on the official page.`;
  }
  const needs = requirementsOf(o.description);
  if (needs.length && has(words, ['sert', 'teleb', 'kimler', 'requirement', 'eligib'])) return `${az ? REQUIREMENTS : 'What you need'}: ${needs.join('; ')}.`;
  if (has(words, ['tarix', 'vaxt', 'baglan', 'deadline', 'when'])) {
    if (isOpenEnded(o.deadline)) return az ? 'Son tarix yoxdur, istənilən vaxt müraciət edə bilərsən.' : 'There is no deadline, you can apply at any time.';
    const trip = formatRange(o.start_date, o.end_date, lang);
    const left = T[lang].left(daysUntil(o.deadline));
    return az ? `Son tarix ${formatDate(o.deadline, lang)}, ${left}.${trip ? ` Proqramın tarixi: ${trip}.` : ''}` : `The deadline is ${formatDate(o.deadline, lang)}, ${left}.${trip ? ` The programme: ${trip}.` : ''}`;
  }
  return null;
}

/** Answers from the current list: at once, without an account and without the AI. */
export function answerFromList(q: Asked): Reply {
  const { lang, open, turn = 0, shown = [], saved } = q;
  const t = T[lang];
  const az = lang === 'az';
  const words = wordsOf(q.question);
  const all = words.join(' ');
  const any = (...whole: string[]) => words.some((w) => whole.includes(w));
  let wish = understand(q.question, open.map((o) => o.city));
  const say = (text: string, found: Opportunity[] = [], more: { sure?: boolean; link?: Reply['link'] } = {}): Reply => ({
    text, ids: found.slice(0, 4).map((o) => o.id), next: suggestions(open, lang, { saved, turn: turn + 1, except: q.question }).slice(0, 3), source: t.source, wish, sure: more.sure ?? true, link: more.link,
  });
  const suggest = (from = open) => {
    const best = recommend(q, from);
    return best && say(best.text, [best.item]);
  };

  // ---- Small talk ----
  if (words.length <= 4 && any('salam', 'salamlar', 'hello', 'hi', 'hey', 'aloha')) {
    const hello = open.length ? t.hi(open.length, open[0].title, t.left(daysUntil(open[0].deadline))) : [t.hiEmpty];
    return say(pick(open.length && isOpenEnded(open[0].deadline) ? hello.slice(1) : hello, turn));
  }
  if (words.length <= 5 && has(words, ['sagol', 'tesekkur', 'minnetdar', 'cox yaxsi', 'thank'])) return say(pick(t.thanks, turn));
  if (all.includes('sen kim') || all.includes('who are you') || (has(words, ['bacarir', 'komek ede', 'can you']) && words.length <= 6)) return say(t.who(open.length));

  // ---- The person's own list ----
  if (has(words, ['siyahim', 'saxladig', 'saxlamis', 'muracietler', 'my list']) || (has(words, ['muraciet']) && has(words, ['etmis', 'etdiy']))) {
    const mine = open.filter((o) => saved?.has(o.id));
    if (!mine.length) {
      const best = recommend(q);
      return best ? say(`${t.listEmpty} ${best.text}`, [best.item]) : say(t.listEmpty);
    }
    const parts = (['saved', 'applied', 'accepted'] as const).map((s) => [mine.filter((o) => saved!.get(o.id)!.status === s).length, t.counts[s]] as const).filter(([n]) => n).map(([n, s]) => `${n} ${s}`);
    const next = mine.find((o) => saved!.get(o.id)!.status === 'saved');
    const left = next ? prepItems(next).filter((s) => !saved!.get(next.id)!.checklist?.includes(s)).length : 0;
    return say(t.list(mine.length, parts.join(', ')) + (next ? t.listNext(next.title, t.left(daysUntil(next.deadline)), left) : ''), mine, { link: { to: '/app/tracker', label: az ? 'Siyahımı aç' : 'Open my list' } });
  }

  // ---- What suits the person ----
  const more = words.length <= 4 && has(words, ['basqa', 'daha', 'diger', 'davam', 'novbeti', 'more', 'others', 'else']);
  if (has(words, ['uygun', 'tovsiye', 'meslehet', 'teklif', 'surpriz', 'tesaduf', 'suit', 'recommend', 'suggest']) || all.includes('en yaxsi') || (has(words, ['hansi', 'neye', 'hara']) && has(words, ['muraciet', 'getmeli', 'gedim']))) {
    const from = isEmpty(wish) ? open : open.filter((o) => fits(wish, o));
    const best = suggest(from.length ? from : open);
    if (best) return best;
  }

  // ---- How things work ----
  const how = any('nece', 'nedir', 'niye', 'neler', 'haradan', 'demekdir', 'kimler', 'kim', 'lazimdir', 'lazim', 'how', 'why') || has(words, ['izah', 'what is', 'what do', 'need']);
  if (wish.program && (how || has(words, ['haqqinda', 'barede', 'about']))) {
    const p = PROGRAM_PAGES.find((x) => x.name === wish.program);
    if (p) {
      const here = open.filter((o) => o.program === p.name);
      const x = p.text[lang];
      return say(`${pick([x.tagline, `${p.name}: ${x.tagline}`], turn).replace(/\.$/, '')}. ${pick([x.who, x.costs], turn)} ${t.programOpen(here.length)}`, here, { link: { to: `/programs/${p.slug}`, label: p.name } });
    }
  }
  const local = localIn(q.question);
  if (local && !(more && isEmpty(wish))) {
    const here = open.filter((o) => o.program === local.name);
    const fact = here.length ? factOf(here[0], words, lang) : null;
    if (fact) return say(fact, here);
    const needs = `${az ? REQUIREMENTS : 'What you need'}: ${local.requirements.join('; ')}.`;
    const intake = here.length ? '' : local.status === 'check' ? t.localCheck : local.status === 'closed' ? `${t.localClosed} ${local.season}` : '';
    return say([`${local.name}: ${local.tagline}.`, intake, needs].filter(Boolean).join(' '), here, here.length ? {} : { link: { to: `/programs/${local.id}`, label: local.name } });
  }
  const topics: [string, boolean][] = [
    ['visa-documents', has(words, ['viza', 'visa', 'pasport', 'passport', 'sigorta', 'insurance']) || (has(words, ['sened', 'document']) && how)],
    ['sending-organisation', has(words, ['gonderen', 'sending org'])],
    ['youth-exchange', how && wish.kind === 'youth_exchange' && !placed(wish)],
    ['motivation-letter', has(words, ['motivasiya', 'mektub', 'motivation', 'letter'])],
  ];
  const guide = topics.filter(([, asked]) => asked).map(([slug]) => GUIDES.find((g) => g.slug === slug)).find(Boolean);
  if (guide) {
    // Another part of the guide each time.
    const parts = guide.text[lang].sections.filter((s) => s.p.length);
    const part = pick(parts, turn);
    return say(`${part.h.replace(/^\d+\.\s*/, '')}: ${short(part.p[0])}`, [], { link: { to: `/guides/${guide.slug}`, label: guide.text[lang].title } });
  }
  if ((/neçə/i.test(q.question) || has(words, ['say', 'statistik', 'how many'])) && isEmpty(wish)) return say(numbers(q), open);

  const score = (a: (typeof answers)[number]) => new Set(a.keywords.filter((k) => words.includes(k) || (k.length >= 4 && words.some((w) => w.startsWith(k))))).size;
  const ready = [...answers].sort((a, b) => score(b) - score(a))[0];
  if (score(ready) > 0 && isEmpty(without(wish, 'money')) && (isEmpty(wish) || how || any('openly', 'ai', 'limit'))) return say(ready.answer[lang], [], { link: ready.link && { to: ready.link.to, label: ready.link.label[lang] } });

  // ---- One opening by its name ----
  const named = placed(wish) ? [] : namedIn(words, open);
  if (named.length) return say(named.length === 1 ? (factOf(named[0], words, lang) ?? `“${named[0].title}”: ${summary(named[0], lang)}`) : t.byWords, named);

  // ---- Conditions ----
  // "Bəs İtaliyada?" and "Başqa nə var?" go on from the last question.
  const goesOn = !isEmpty(wish) && has(words.slice(0, 1), ['bes', 'onda', 'yalniz', 'ancaq', 'onlardan', 'bunlardan', 'hem', 'and', 'only']);
  if (goesOn || (more && isEmpty(wish))) wish = changed(q.before ?? {}, wish);
  if (!isEmpty(wish)) {
    let found = open.filter((o) => fits(wish, o));
    if (more) {
      const rest = found.filter((o) => !shown.includes(o.id));
      return rest.length ? say(t.more, rest) : say(t.noMore);
    }
    if (found.length) {
      // Not seen yet first, when there are more than fit.
      if (found.length > 4) found = [...found].sort((a, b) => Number(shown.includes(a.id)) - Number(shown.includes(b.id)));
      if (found.length === 1) return say(upperFirst(pick(t.one(where(wish, lang), about(wish, lang), found[0].title, summary(found[0], lang)), turn), lang), found);
      const first = found.reduce((a, b) => (a.deadline <= b.deadline ? a : b));
      const text = pick(t.many(where(wish, lang), found.length, about(wish, lang), { date: dateOf(first, lang), left: t.left(daysUntil(first.deadline)), title: first.title }, wish.funded ? 0 : found.filter((o) => o.costs === 'full').length), turn);
      return say(upperFirst(text, lang) + (found.length > 4 ? t.four : ''), found);
    }
    if (wish.paid && !placed(wish) && !wish.kind) {
      const unknown = open.filter((o) => o.costs === ('unknown' satisfies Costs));
      return say(t.noPaid + (unknown.length ? t.unknownCosts(unknown.length) : ''), unknown);
    }
    const asked = lowerIn([where(wish, lang), about(wish, lang)].filter(Boolean).join(', '), lang);
    for (const w of wider(wish)) {
      const near = open.filter((o) => fits(w, o));
      if (near.length) return say(t.near(asked), near);
    }
    return say(pick(t.nothing(asked), turn));
  }

  // ---- Words of the title, the organiser or the description ----
  const useful = words.filter((w) => w.length >= 4 && !COMMON.some((c) => w.startsWith(c)));
  const text = (o: Opportunity) => plain([o.title, o.program, o.organizer, o.country, o.city, o.description].join(' '));
  const hits = new Map(open.map((o) => [o, useful.filter((w) => text(o).includes(w.length > 6 ? w.slice(0, 6) : w)).length]));
  const found = open.filter((o) => hits.get(o)! > 0).sort((a, b) => hits.get(b)! - hits.get(a)!);
  if (found.length) return say(t.byWords, found, { sure: useful.length <= 2 });
  if (open.length && (has(words, ['furset', 'proqram', 'goster', 'elan', 'hansi', 'opportunit', 'program']) || all === 'ne var')) return say(numbers(q), open);
  return say(pick(t.lost, turn), [], { sure: false });
}

/** Questions that have an answer now. They are made from the list, and take turns. */
export function suggestions(open: Opportunity[], lang: Lang, { saved, turn = 0, except = '' }: { saved?: Map<string, SavedItem>; turn?: number; except?: string } = {}): string[] {
  const a = T[lang].ask;
  if (!open.length) return [a.letter, a.visa].filter((s) => s !== except);
  const count = <K>(keys: K[]) => {
    const m = new Map<K, number>();
    for (const k of keys) m.set(k, (m.get(k) ?? 0) + 1);
    return [...m].sort((x, y) => y[1] - x[1]).map(([k]) => k);
  };
  const others = [
    ...count(open.filter((o) => !o.is_online && o.country in COUNTRY_COORDS).map((o) => o.country)).slice(0, 5).map(a.place),
    ...(open.some((o) => o.costs === 'full') ? [a.free] : []),
    ...(open.some((o) => daysUntil(o.deadline) <= 7) ? [a.week] : []),
    ...(open.some((o) => o.is_online) ? [a.online] : []),
    ...(open.some((o) => o.costs === 'none' || o.costs === 'partial') ? [a.paid] : []),
    ...count(open.map((o) => o.kind)).filter((k) => k !== 'online' && k !== 'other').slice(0, 3).map((k) => a.kind(KINDS[k][lang])),
    ...count(open.filter((o) => o.start_date).map((o) => Number(o.start_date!.slice(5, 7)))).slice(0, 2).map((m) => a.month(upperFirst(monthName(m, lang), lang))),
    ...(open.some((o) => createdDaysAgo(o) < 14) ? [a.fresh] : []),
    ...(saved?.size ? [a.list] : []),
    a.letter, a.visa,
  ];
  // A different start each time, and steps that mix the kinds of questions.
  const step = others.length % 3 === 0 ? 4 : 3;
  const mixed = new Set([...others.map((_, i) => others[(turn + i * step) % others.length]), ...others]);
  return [a.me, ...mixed].filter((s) => s !== except);
}
