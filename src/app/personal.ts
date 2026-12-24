import { statedAges } from './details';
import { completeness } from './profileProgress';
import type { LangLevel, Opportunity, Profile, ProfileTheme, SavedItem, UserPrefs } from './types';
import { isOpenEnded } from './util';

// Personalisation helpers: profile colours, age rules, the travel "passport",
// achievements. Labels live in text.ts.

/** Cover colour and swatch per profile colour (full class names so Tailwind keeps them). */
export const THEMES: Record<ProfileTheme, { cover: string; swatch: string }> = {
  teal: { cover: 'bg-[#003b95]', swatch: 'bg-[#003b95]' },
  coral: { cover: 'bg-[#a30000]', swatch: 'bg-[#a30000]' },
  violet: { cover: 'bg-[#5b3f8f]', swatch: 'bg-[#5b3f8f]' },
  ocean: { cover: 'bg-[#0f6a9c]', swatch: 'bg-[#0f6a9c]' },
  forest: { cover: 'bg-[#23633f]', swatch: 'bg-[#23633f]' },
  sunset: { cover: 'bg-[#94500f]', swatch: 'bg-[#94500f]' },
};
export const THEME_IDS = Object.keys(THEMES) as ProfileTheme[];

export const LANG_LEVELS: LangLevel[] = ['A1', 'A2', 'B1', 'B2', 'C1', 'C2', 'native'];

/** ISO codes for the stamps in the travel passport (names as in taxonomy COUNTRIES). */
const ISO: Record<string, string> = {
  Azərbaycan: 'AZ', Azerbaijan: 'AZ', Almaniya: 'DE', Germany: 'DE', Avstriya: 'AT', Austria: 'AT', Belçika: 'BE', Belgium: 'BE',
  Bolqarıstan: 'BG', Bulgaria: 'BG', Çexiya: 'CZ', Czechia: 'CZ', 'Czech Republic': 'CZ', Estoniya: 'EE', Estonia: 'EE',
  Fransa: 'FR', France: 'FR', Gürcüstan: 'GE', Georgia: 'GE', Xorvatiya: 'HR', Croatia: 'HR', İspaniya: 'ES', Spain: 'ES',
  İtaliya: 'IT', Italy: 'IT', Latviya: 'LV', Latvia: 'LV', Litva: 'LT', Lithuania: 'LT', Macarıstan: 'HU', Hungary: 'HU',
  Niderland: 'NL', Netherlands: 'NL', Polşa: 'PL', Poland: 'PL', Portuqaliya: 'PT', Portugal: 'PT', Rumıniya: 'RO', Romania: 'RO',
  Serbiya: 'RS', Serbia: 'RS', Slovakiya: 'SK', Slovakia: 'SK', Sloveniya: 'SI', Slovenia: 'SI', Türkiyə: 'TR', Turkey: 'TR',
  Türkiye: 'TR', Ukrayna: 'UA', Ukraine: 'UA', Yunanıstan: 'GR', Greece: 'GR', İsveç: 'SE', Sweden: 'SE', Norveç: 'NO', Norway: 'NO',
  Finlandiya: 'FI', Finland: 'FI', Danimarka: 'DK', Denmark: 'DK', İslandiya: 'IS', Iceland: 'IS', İsveçrə: 'CH', Switzerland: 'CH',
  İrlandiya: 'IE', Ireland: 'IE', 'Böyük Britaniya': 'GB', 'United Kingdom': 'GB', UK: 'GB', Lüksemburq: 'LU', Luxembourg: 'LU',
  Kipr: 'CY', Cyprus: 'CY', Malta: 'MT', Bosniya: 'BA', 'Bosnia and Herzegovina': 'BA', Albaniya: 'AL', Albania: 'AL',
  Monteneqro: 'ME', Montenegro: 'ME', 'Şimali Makedoniya': 'MK', 'North Macedonia': 'MK', ABŞ: 'US', 'United States': 'US', USA: 'US',
  Kanada: 'CA', Canada: 'CA', Yaponiya: 'JP', Japan: 'JP', 'Cənubi Koreya': 'KR', 'South Korea': 'KR', Qazaxıstan: 'KZ', Kazakhstan: 'KZ',
  Özbəkistan: 'UZ', Uzbekistan: 'UZ',
};
export const countryCode = (name: string) => ISO[name] ?? ISO[name.trim()] ?? name.slice(0, 2).toUpperCase();

export function countryFlag(name: string): string {
  const code = countryCode(name);
  return /^[A-Z]{2}$/.test(code) ? String.fromCodePoint(...Array.from(code, (c) => 127397 + c.charCodeAt(0))) : '🌍';
}

/** Countries for the passport: where the user was accepted (in Openly) plus past experience abroad. */
export function visitedCountries(prefs: UserPrefs | undefined, accepted: Pick<Opportunity, 'country' | 'is_online'>[]): string[] {
  const all = [...accepted.filter((o) => !o.is_online).map((o) => o.country), ...(prefs?.experiences ?? []).map((e) => e.country ?? '')];
  return [...new Set(all.map((c) => c.trim()).filter((c) => c && c !== 'Azərbaycan'))];
}

/**
 * Typical age limits: youth exchanges 13–30, European Solidarity Corps 18–30,
 * training courses and seminars 18+. Calls can differ; this is only a hint. A limit that the
 * listing itself names comes first.
 */
export function ageRange(o: Pick<Opportunity, 'kind' | 'program'> & { description?: string }): [number, number | null] | null {
  const stated = statedAges(o.description ?? '');
  if (stated) return stated;
  if (o.program === 'European Solidarity Corps') return [18, 30];
  if (o.kind === 'youth_exchange') return [13, 30];
  if (o.kind === 'training' || o.kind === 'seminar') return [18, null];
  return null;
}

/** The year that an age limit is about: when it starts, or this one for programmes without a deadline. */
export function yearOf(o: Pick<Opportunity, 'deadline' | 'start_date'>): number {
  const when = o.start_date ?? (isOpenEnded(o.deadline) ? null : o.deadline);
  return when ? Number(when.slice(0, 4)) : new Date().getFullYear();
}

/** Whether the user's age fits the usual limits ('young' / 'old' when it doesn't, null when unknown). */
export function ageFit(o: Pick<Opportunity, 'kind' | 'program' | 'deadline' | 'start_date'> & { description?: string }, birthYear?: number): 'ok' | 'young' | 'old' | null {
  const range = ageRange(o);
  if (!birthYear || !range) return null;
  // Age in the year the activity starts; the year difference can be one more than
  // the real age, so the upper limit gets a year of slack.
  const age = yearOf(o) - birthYear;
  if (age < range[0]) return 'young';
  if (range[1] !== null && age > range[1] + 1) return 'old';
  return 'ok';
}

/** Days from start to end, when both dates are known. */
export function durationDays(o: Pick<Opportunity, 'start_date' | 'end_date'>): number | null {
  if (!o.start_date || !o.end_date) return null;
  return Math.round((new Date(o.end_date).getTime() - new Date(o.start_date).getTime()) / 86_400_000) + 1;
}

export type BadgeId = 'first_save' | 'first_apply' | 'five_apply' | 'accepted' | 'profile' | 'polyglot' | 'traveller' | 'resilient';

/** Achievements, earned from what the user has done; the order is the display order. */
export function badges(profile: Profile, items: SavedItem[], countries: string[]): { id: BadgeId; emoji: string; earned: boolean }[] {
  const sent = items.filter((i) => i.status !== 'saved').length;
  return [
    { id: 'first_save', emoji: '🔖', earned: items.length > 0 },
    { id: 'first_apply', emoji: '🚀', earned: sent > 0 },
    { id: 'five_apply', emoji: '🔥', earned: sent >= 5 },
    { id: 'accepted', emoji: '🎉', earned: items.some((i) => i.status === 'accepted') },
    { id: 'profile', emoji: '🌟', earned: completeness(profile).percent >= 100 },
    { id: 'polyglot', emoji: '🗣️', earned: (profile.prefs?.languages?.length ?? 0) >= 3 },
    { id: 'traveller', emoji: '🧭', earned: countries.length >= 3 },
    { id: 'resilient', emoji: '💪', earned: items.some((i) => i.status === 'rejected') && sent >= 2 },
  ];
}
