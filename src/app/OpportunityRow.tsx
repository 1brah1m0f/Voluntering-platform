import type { ReactNode } from 'react';
import { Link } from 'react-router-dom';
import { CalendarRange, Check, Globe2, MapPin, UserRound } from 'lucide-react';
import { useLang } from '../i18n';
import { ageRange } from './personal';
import { KINDS } from './taxonomy';
import { useAppText } from './text';
import type { Opportunity } from './types';
import { dayMonth, daysUntil, formatRange } from './util';

/** How close a deadline is. The only thing red and amber are used for in lists. */
export function urgency(days: number): 'closed' | 'urgent' | 'soon' | 'calm' {
  return days < 0 ? 'closed' : days <= 3 ? 'urgent' : days <= 7 ? 'soon' : 'calm';
}

const TILE = {
  closed: 'bg-slate-100 text-slate-500',
  urgent: 'bg-coral-700 text-white',
  soon: 'bg-amber-100 text-amber-950',
  calm: 'bg-brand-50 text-brand-900',
};
const LEFT = {
  closed: 'text-slate-500',
  urgent: 'text-coral-700',
  soon: 'text-amber-800',
  calm: 'text-slate-600',
};

/** The application deadline as a calendar leaf: the first thing to read in every list. */
export function DateTile({ deadline, className = '' }: { deadline: string; className?: string }) {
  const { lang } = useLang();
  const [day, month] = dayMonth(deadline, lang);
  return (
    <span className={`flex h-16 w-16 shrink-0 flex-col items-center justify-center rounded-lg leading-none ${TILE[urgency(daysUntil(deadline))]} ${className}`}>
      <span className="text-2xl font-bold">{day}</span>
      <span className="mt-1 text-[0.75rem] font-medium">{month}</span>
    </span>
  );
}

export function DaysLeft({ deadline, className = '' }: { deadline: string; className?: string }) {
  const { tx } = useAppText();
  const d = daysUntil(deadline);
  return <span className={`whitespace-nowrap text-sm font-semibold ${LEFT[urgency(d)]} ${className}`}>{tx.daysLeft(d)}</span>;
}

/** Who pays, in words. Unknown is left out rather than shown as "not specified". */
export function CostNote({ o, className = '' }: { o: Pick<Opportunity, 'costs'>; className?: string }) {
  const { tx } = useAppText();
  if (o.costs === 'unknown') return null;
  return (
    <span className={`inline-flex items-center gap-1.5 text-sm ${o.costs === 'full' ? 'font-semibold text-emerald-800' : 'text-slate-600'} ${className}`}>
      {o.costs === 'full' && <Check className="h-4 w-4 shrink-0" strokeWidth={2.5} aria-hidden="true" />}
      {tx.card.costs[o.costs]}
    </span>
  );
}

/**
 * One opportunity in a list. Everything needed to decide whether to open it:
 * deadline, name, place, dates, age, who pays. The whole row is the link.
 */
export function OpportunityRow({ o, fits, action, heading: H = 'h3' }: { o: Opportunity; fits?: string; action?: ReactNode; heading?: 'h2' | 'h3' }) {
  const { tx, lang } = useAppText();
  const age = ageRange(o);
  const closed = daysUntil(o.deadline) < 0;
  const place = o.is_online ? tx.list.online : [o.city, o.country].filter(Boolean).join(', ');
  const dates = formatRange(o.start_date, o.end_date, lang);
  // Online and self-funded says nothing: there is nothing to pay for.
  const showCosts = o.costs !== 'unknown' && !(o.is_online && o.costs === 'none');
  return (
    <li className="relative flex gap-3.5 px-3.5 py-4 transition-colors hover:bg-slate-50 sm:gap-5 sm:px-5 sm:py-5">
      <div className="flex w-16 shrink-0 flex-col items-center">
        <DateTile deadline={o.deadline} />
        <DaysLeft deadline={o.deadline} className="mt-1.5 text-center text-[0.8125rem]! leading-tight whitespace-normal! sm:hidden" />
      </div>
      <div className="min-w-0 flex-1">
        <H className={`text-[1.0625rem] font-semibold leading-snug sm:text-lg ${closed ? 'text-slate-600!' : ''}`}>
          <Link to={`/o/${o.id}`} className="after:absolute after:inset-0 hover:text-brand-700 focus-visible:ring-0! focus-visible:after:ring-2 focus-visible:after:ring-inset focus-visible:after:ring-brand-600">
            {o.title}
          </Link>
          {!o.published && <span className="ml-2 rounded bg-amber-100 px-1.5 py-0.5 align-middle text-xs font-semibold text-amber-900">{tx.list.draft}</span>}
        </H>
        <p className="mt-0.5 text-sm text-slate-600">
          {KINDS[o.kind][lang]}, {o.program}
        </p>
        <ul className="mt-2 flex flex-wrap items-center gap-x-4 gap-y-1 text-sm text-slate-700">
          {place && (
            <li className="inline-flex items-center gap-1.5">
              {o.is_online ? <Globe2 className="h-4 w-4 shrink-0 text-slate-500" aria-hidden="true" /> : <MapPin className="h-4 w-4 shrink-0 text-slate-500" aria-hidden="true" />}
              {place}
            </li>
          )}
          {dates && (
            <li className="hidden items-center gap-1.5 md:inline-flex">
              <CalendarRange className="h-4 w-4 shrink-0 text-slate-500" aria-hidden="true" />
              {dates}
            </li>
          )}
          {age && (
            <li className="inline-flex items-center gap-1.5">
              <UserRound className="h-4 w-4 shrink-0 text-slate-500" aria-hidden="true" />
              {tx.card.age(age[0], age[1])}
            </li>
          )}
          {showCosts && (
            <li className={action ? 'hidden sm:block' : ''}>
              <CostNote o={o} />
            </li>
          )}
        </ul>
        {fits && <p className="mt-2 text-sm text-brand-700">{fits}</p>}
        {action && (
          <div className="mt-2.5 flex flex-wrap items-center justify-between gap-2 sm:hidden">
            {showCosts ? <CostNote o={o} /> : <span />}
            <div className="relative z-10 shrink-0">{action}</div>
          </div>
        )}
      </div>
      <div className="hidden shrink-0 flex-col items-end justify-between gap-3 sm:flex">
        <DaysLeft deadline={o.deadline} />
        {action && <div className="relative z-10">{action}</div>}
      </div>
    </li>
  );
}

/** Rows share one panel and are separated by lines, instead of a card each. */
export function RowList({ children }: { children: ReactNode }) {
  return <ul className="divide-y divide-line overflow-hidden rounded-2xl border border-line bg-white">{children}</ul>;
}
