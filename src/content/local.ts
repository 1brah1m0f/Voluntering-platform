import type { Details } from '../app/details.ts';
import data from './local-programs.json' with { type: 'json' };

// Volunteering programmes in Azerbaijan. local-programs.json is the one place they are kept: the site
// and the Android app show it, and scraper/local_programs.py puts those that take applications among
// the openings when the file changes.

export interface LocalProgram {
  /** Also the address: /programs/:id. */
  id: string;
  /** The same as Opportunity.program of its opening. */
  name: string;
  /** What people also call it, for questions in the chat. */
  aka: string[];
  organizer: string;
  /**
   * rolling: applications are taken all the time. closed: in rounds, and none is open now.
   * check: there is a page to apply on, but nothing that shows people are taken now.
   */
  status: 'open' | 'rolling' | 'check' | 'closed';
  /** The last day of the round, when it is open. */
  deadline: string | null;
  /** When the rounds were, for programmes that are closed now. */
  season: string | null;
  /** Name of the opening. */
  title: string;
  /** One line for lists. */
  tagline: string;
  about: string;
  requirements: string[];
  documents: string[];
  steps: string[];
  benefits: string[];
  /** What else to know, such as that the page names no age limit. */
  note: string | null;
  /** '' when it runs in more than one place; those are in regions, when they are named. */
  city: string;
  regions: string | null;
  online: boolean;
  start_date: string | null;
  end_date: string | null;
  costs: 'full' | 'partial' | 'none' | 'unknown';
  interests: string[];
  /** The page to apply on, or the one to follow while it is closed. */
  url: string;
  /** The page about it, when that is another one. */
  info_url: string | null;
}

/** The day the facts were checked. */
export const LOCAL_CHECKED: string = data.checked;
export const LOCAL_PROGRAMS = data.programs as LocalProgram[];

/** Not the organiser's own page: a portal that repeats its announcements. */
export const isPortal = (url: string) => /^https:\/\/(www\.)?(edumap|careerbridge|inkishaf|azertag)\.az\//.test(url);

export const localProgram = (id: string) => LOCAL_PROGRAMS.find((p) => p.id === id);
export const localProgramByName = (name: string) => LOCAL_PROGRAMS.find((p) => p.name === name);

/** Headings as in the text of its opening. */
export function localDetails(p: LocalProgram): Details {
  const parts = [
    { title: 'Minimum şərtlər', items: p.requirements, numbered: false },
    { title: 'Sənədlər', items: p.documents, numbered: false },
    { title: 'Seçim mərhələləri', items: p.steps, numbered: true },
    { title: 'Könüllü nə qazanır', items: p.benefits, numbered: false },
  ];
  return { intro: p.about, parts: parts.filter((x) => x.items.length > 0), note: p.note ?? '' };
}
