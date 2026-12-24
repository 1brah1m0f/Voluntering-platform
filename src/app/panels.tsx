import type { ReactNode } from 'react';
import { ArrowRight, ChevronRight, Search, type LucideIcon } from 'lucide-react';
import { Link } from 'react-router-dom';
import { useLang } from '../i18n';
import { WorldMap } from '../components/WorldMap';
import { QUIZ_COPY, quizDone } from './quiz';
import { COUNTRY_COORDS } from './geo';
import { countryCode } from './personal';
import type { Opportunity } from './types';

/** Title of a part of a page, with a way to see all of it. */
export function Heading({ id, title, to, link }: { id?: string; title: string; to?: string; link?: string }) {
  return (
    <div className="mb-2.5 flex min-h-9 items-center justify-between gap-4">
      <h2 id={id} className="text-lg font-bold leading-tight sm:text-xl">
        {title}
      </h2>
      {to && (
        <Link to={to} className="inline-flex min-h-9 shrink-0 items-center gap-0.5 text-sm font-semibold text-brand-700 hover:underline">
          {link}
          <ChevronRight className="h-4 w-4" aria-hidden="true" />
        </Link>
      )}
    </div>
  );
}

/** Ways to other pages, one under another in a white card. */
export function LinkPanel({ children }: { children: ReactNode }) {
  return <ul className="card overflow-hidden [&>li+li]:before:ml-14 [&>li+li]:before:block [&>li+li]:before:border-t [&>li+li]:before:border-line">{children}</ul>;
}

export function LinkRow({ to, onClick, Icon, title, sub, danger = false }: { to?: string; onClick?: () => void; Icon: LucideIcon; title: string; sub?: string; danger?: boolean }) {
  const cls = 'flex min-h-14 w-full items-center gap-4 px-4 py-2.5 text-left transition-colors hover:bg-slate-50';
  const body = (
    <>
      <Icon className={`h-6 w-6 shrink-0 ${danger ? 'text-rose-700' : 'text-brand-600'}`} aria-hidden="true" />
      <span className="min-w-0 flex-1">
        <span className={`block font-medium ${danger ? 'text-rose-700' : 'text-ink'}`}>{title}</span>
        {sub && <span className="block text-sm text-slate-600">{sub}</span>}
      </span>
      {to && <ChevronRight className="h-5 w-5 shrink-0 text-slate-500" aria-hidden="true" />}
    </>
  );
  return (
    <li>
      {to ? (
        <Link to={to} className={cls}>
          {body}
        </Link>
      ) : (
        <button type="button" onClick={onClick} className={cls}>
          {body}
        </button>
      )}
    </li>
  );
}

/** The search on the blue band. */
export function BandSearch({ value, onChange, onSubmit, placeholder, children }: { value: string; onChange: (v: string) => void; onSubmit?: () => void; placeholder: string; children?: ReactNode }) {
  return (
    <form
      role="search"
      onSubmit={(e) => {
        e.preventDefault();
        onSubmit?.();
      }}
      className="flex h-13 items-center rounded-2xl bg-white pl-4 pr-1 text-ink focus-within:ring-3 focus-within:ring-sun"
    >
      <Search className="h-5 w-5 shrink-0 text-slate-500" aria-hidden="true" />
      <input
        type="search"
        enterKeyHint="search"
        value={value}
        onChange={(e) => onChange(e.target.value)}
        placeholder={placeholder}
        aria-label={placeholder}
        className="h-full min-w-0 flex-1 bg-transparent px-3 text-base text-ink placeholder:text-slate-500 focus-visible:ring-0!"
      />
      {children}
    </form>
  );
}

const MAP_COPY = {
  az: { title: 'Xəritədə axtar', sub: (c: number, n: number) => `${c} ölkədə ${n} açıq fürsət`, alt: 'Fürsət olan ölkələr' },
  en: { title: 'Search on the map', sub: (c: number, n: number) => `${n} open in ${c} countries`, alt: 'Countries with opportunities' },
};

/** Openings on site, by country. Online ones have no place on a map. */
export function byCountry(open: Opportunity[]): [string, Opportunity[]][] {
  const by = new Map<string, Opportunity[]>();
  for (const o of open) if (!o.is_online && o.country) by.set(o.country, [...(by.get(o.country) ?? []), o]);
  return [...by].sort((a, b) => b[1].length - a[1].length || a[1][0].deadline.localeCompare(b[1][0].deadline));
}

export function MapCard({ open }: { open: Opportunity[] }) {
  const { lang } = useLang();
  const t = MAP_COPY[lang];
  const places = byCountry(open).filter(([c]) => c in COUNTRY_COORDS);
  if (!places.length) return null;
  return (
    <Link to="/app/map" className="card block overflow-hidden transition-shadow duration-200 ease-openly hover:shadow-lift">
      <WorldMap
        label={t.alt}
        w={400}
        h={190}
        marks={Object.fromEntries(places.map(([c]) => [countryCode(c), 'var(--place)']))}
        pins={places.slice(0, 8).map(([c, list]) => ({ ...COUNTRY_COORDS[c], text: String(list.length) }))}
      />
      <span className="flex items-center justify-between gap-3 px-4 py-3">
        <span>
          <span className="block font-semibold text-ink">{t.title}</span>
          <span className="block text-sm text-slate-600">{t.sub(places.length, places.reduce((n, [, l]) => n + l.length, 0))}</span>
        </span>
        <ArrowRight className="h-5 w-5 text-brand-600" aria-hidden="true" />
      </span>
    </Link>
  );
}

/** Invites to the test, until it has been taken in this browser. */
export function QuizCard({ always = false }: { always?: boolean }) {
  const { lang } = useLang();
  const t = QUIZ_COPY[lang];
  if (!always && quizDone()) return null;
  return (
    <Link to="/test" className="flex items-center gap-4 rounded-2xl bg-(--band) p-5 text-[#fff] transition-shadow duration-200 ease-openly hover:shadow-lift">
      <span className="min-w-0 flex-1">
        <span className="block text-lg font-bold leading-tight">{t.title}</span>
        <span className="mt-1 block text-sm text-[#fff]/85">{t.invite}</span>
      </span>
      <ArrowRight className="h-6 w-6 shrink-0" aria-hidden="true" />
    </Link>
  );
}
