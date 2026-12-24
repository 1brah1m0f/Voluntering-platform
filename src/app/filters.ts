import type { Kind, Opportunity } from './types';
import { INTERESTS, KINDS, type InterestId } from './taxonomy';
import { daysUntil } from './util';

// List filters as URL parameters. Shared by the opportunities page and by saved
// searches (a saved search is just these parameters).

export const ONLINE = '__online__';
/** The country the site is for, by its name in the data. */
export const HOME = 'Azərbaycan';

export interface Filters {
  q: string;
  /** Only my interests. Off unless chosen (mine=1), so nothing is hidden without the user knowing. */
  forYou: boolean;
  program: string;
  kind: Kind | '';
  country: string;
  topic: InterestId | '';
  soon: boolean;
  funded: boolean;
  showClosed: boolean;
}

export const NO_FILTERS: Filters = { q: '', forYou: false, program: '', kind: '', country: '', topic: '', soon: false, funded: false, showClosed: false };

export function readFilters(params: URLSearchParams, myInterests: string[]): Filters {
  const flag = (key: string) => params.get(key) === '1';
  return {
    q: params.get('q') ?? '',
    forYou: myInterests.length > 0 && flag('mine'),
    program: params.get('program') ?? '',
    kind: (params.get('kind') ?? '') as Kind | '',
    country: params.get('country') ?? '',
    topic: (params.get('topic') && params.get('topic')! in INTERESTS ? params.get('topic') : '') as InterestId | '',
    soon: flag('soon'),
    funded: flag('funded'),
    showClosed: flag('closed'),
  };
}

const PLAIN: Record<string, string> = { ə: 'e', ı: 'i', ö: 'o', ü: 'u', ğ: 'g', ş: 's', ç: 'c' };
/** Lower case without Azerbaijani marks, so "italiya", "İtaliya" and "ITALIYA" are the same word. */
export const plain = (s: string) =>
  s
    .replace(/[İI]/g, 'i')
    .toLowerCase()
    .replace(/[əıöüğşç]/g, (c) => PLAIN[c]);

/** Everything a person might type to find this opportunity, type and topic names in both languages included. */
const searchText = (o: Opportunity) =>
  plain(
    [
      o.title, o.program, o.organizer, o.country, o.city, o.description, o.is_online ? 'onlayn online' : '',
      KINDS[o.kind].az, KINDS[o.kind].en,
      ...o.interests.flatMap((i) => (INTERESTS[i as InterestId] ? [INTERESTS[i as InterestId].az, INTERESTS[i as InterestId].en] : [i])),
    ].join(' '),
  );

export function applyFilters(list: Opportunity[], f: Filters, myInterests: string[]): Opportunity[] {
  // Every word has to match, in any order: "italiya mübadilə".
  const words = plain(f.q).split(/\s+/).filter(Boolean);
  return list.filter((o) => {
    const d = daysUntil(o.deadline);
    if (!f.showClosed && d < 0) return false;
    if (f.soon && (d < 0 || d > 7)) return false;
    if (f.funded && o.costs !== 'full') return false;
    if (f.program && o.program !== f.program) return false;
    if (f.kind && o.kind !== f.kind) return false;
    if (f.country === ONLINE ? !o.is_online : f.country && o.country !== f.country) return false;
    if (f.topic && !o.interests.includes(f.topic)) return false;
    if (f.forYou && myInterests.length && !o.interests.some((i) => myInterests.includes(i))) return false;
    if (words.length) {
      const text = searchText(o);
      if (!words.every((w) => text.includes(w))) return false;
    }
    return true;
  });
}

/** The filter part of the URL (sorting and empty values dropped), for saving a search. */
export function filterQuery(params: URLSearchParams): string {
  const keep = new URLSearchParams();
  for (const key of ['q', 'mine', 'program', 'kind', 'country', 'topic', 'soon', 'funded', 'closed']) {
    const v = params.get(key)?.trim();
    if (v) keep.set(key, v);
  }
  return keep.toString();
}
