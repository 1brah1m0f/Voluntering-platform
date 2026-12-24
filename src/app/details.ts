// The text of a listing can hold lists: a line that ends with a colon, then one line for each point
// ("• …" or "1. …"), with an empty line between the parts. The local programmes are written this way
// (scraper/local_programs.py), and the Android app reads the text the same (mobile/lib/data/details.dart).

export interface Part {
  title: string;
  items: string[];
  /** Steps, which come one after another. */
  numbered: boolean;
}

export interface Details {
  intro: string;
  parts: Part[];
  /** What follows the lists, such as when the facts were checked. */
  note: string;
}

export const REQUIREMENTS = 'Minimum şərtlər';

const POINT = /^(?:•|\d+\.)\s+/;

export function detailsOf(text: string): Details {
  const intro: string[] = [];
  const note: string[] = [];
  const parts: Part[] = [];
  for (const block of text.split(/\n{2,}/)) {
    const [first, ...rest] = block.split('\n').map((line) => line.trim()).filter(Boolean);
    if (!first) continue;
    if (first.endsWith(':') && rest.length > 0 && rest.every((line) => POINT.test(line))) {
      parts.push({ title: first.slice(0, -1), items: rest.map((line) => line.replace(POINT, '')), numbered: /^\d/.test(rest[0]) });
    } else {
      (parts.length ? note : intro).push(block.trim());
    }
  }
  return { intro: intro.join('\n\n'), parts, note: note.join('\n\n') };
}

export const requirementsOf = (text: string): string[] => detailsOf(text).parts.find((p) => p.title === REQUIREMENTS)?.items ?? [];

/** The age limit that a list of requirements names: "18–29 yaş", "Ən azı 18 yaş", "Ən çoxu 35 yaş" (then the lower one is 0). */
export function agesIn(requirements: string[]): [number, number | null] | null {
  for (const item of requirements) {
    const range = item.match(/(\d{2})\s*[–-]\s*(\d{2})\s*yaş/);
    if (range) return [Number(range[1]), Number(range[2])];
    const from = item.match(/ən azı\s+(\d{2})\s*yaş/i);
    if (from) return [Number(from[1]), null];
    const to = item.match(/ən çoxu\s+(\d{2})\s*yaş/i);
    if (to) return [0, Number(to[1])];
  }
  return null;
}

/** "18–29 yaş", "16+ yaş", "35 yaşadək" */
export function ageText([min, max]: [number, number | null], lang: 'az' | 'en' = 'az'): string {
  if (min === 0) return lang === 'az' ? `${max} yaşadək` : `up to age ${max}`;
  const range = max === null ? `${min}+` : `${min}–${max}`;
  return lang === 'az' ? `${range} yaş` : `ages ${range}`;
}

export const statedAges = (text: string) => agesIn(requirementsOf(text));
