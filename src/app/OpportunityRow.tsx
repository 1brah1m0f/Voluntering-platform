import { Children, type ReactNode } from 'react';
import { Link } from 'react-router-dom';
import { CalendarRange, Check, Globe2, MapPin, UserRound } from 'lucide-react';
import { useLang } from '../i18n';
import { Rise } from '../lib/motion';
import { ageRange } from './personal';
import { RouteCover } from './RouteCover';
import { KINDS } from './taxonomy';
import { useAppText } from './text';
import type { Opportunity } from './types';
import { dayMonth, daysUntil, formatRange } from './util';

/** How close a deadline is. The only thing coral and amber are used for in lists. */
export function urgency(days: number): 'closed' | 'urgent' | 'soon' | 'calm' {
  return days < 0 ? 'closed' : days <= 3 ? 'urgent' : days <= 7 ? 'soon' : 'calm';
}

const BAND = {
  closed: 'bg-slate-100 text-slate-500',
  urgent: 'bg-coral-600 text-white',
  soon: 'bg-amber-400 text-[#1a1a1a]',
  calm: 'bg-slate-100 text-slate-600',
};
const LEFT = {
  closed: 'text-slate-500',
  urgent: 'text-coral-700',
  soon: 'text-amber-800',
  calm: 'text-slate-600',
};
const DOT = {
  closed: 'bg-slate-300',
  urgent: 'bg-coral-500',
  soon: 'bg-amber-400',
  calm: 'bg-slate-300',
};

/** The application deadline as a calendar leaf. */
export function DateTile({ deadline, className = '' }: { deadline: string; className?: string }) {
  const { lang } = useLang();
  const [day, month] = dayMonth(deadline, lang);
  return (
    <span className={`flex h-16 w-16 shrink-0 flex-col overflow-hidden rounded-lg bg-white text-center leading-none shadow-card ${className}`}>
      <span className={`py-1.5 text-[0.6875rem] font-semibold ${BAND[urgency(daysUntil(deadline))]}`}>{month}</span>
      <span className="flex flex-1 items-center justify-center text-2xl font-bold text-ink">{day}</span>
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
    <span className={`inline-flex items-center gap-1.5 text-sm ${o.costs === 'full' ? 'font-semibold text-emerald-700' : 'text-slate-600'} ${className}`}>
      {o.costs === 'full' && <Check className="h-4 w-4 shrink-0" strokeWidth={2.5} aria-hidden="true" />}
      {tx.card.costs[o.costs]}
    </span>
  );
}

type RowProps = { o: Opportunity; fits?: string; action?: ReactNode; heading?: 'h2' | 'h3' | 'h4'; showDate?: boolean };

/**
 * One opportunity as a card. Everything needed to decide whether to open it: deadline,
 * name, place, dates, age, who pays. The whole card is the link.
 */
export function OpportunityRow({ o, fits, action, heading: H = 'h3', showDate = true }: RowProps) {
  const { tx, lang } = useAppText();
  const age = ageRange(o);
  const closed = daysUntil(o.deadline) < 0;
  const place = o.is_online ? tx.list.online : [o.city, o.country].filter(Boolean).join(', ');
  const dates = formatRange(o.start_date, o.end_date, lang);
  // Online and self-funded says nothing: there is nothing to pay for.
  const showCosts = o.costs !== 'unknown' && !(o.is_online && o.costs === 'none');
  const [day, month] = dayMonth(o.deadline, lang);
  return (
    <article className="card group relative flex gap-4 p-3.5 transition-shadow duration-200 ease-openly hover:shadow-lift sm:gap-5 sm:p-4">
      <div className="flex min-w-0 flex-1 flex-col sm:pl-1">
        {showDate && (
          <p className="mb-1 flex flex-wrap items-center gap-x-2 text-sm text-slate-600">
            <span>{tx.card.until(`${day} ${month}`)}</span>
            <DaysLeft deadline={o.deadline} />
          </p>
        )}
        <H className={`text-[1.0625rem] font-semibold leading-snug sm:text-lg ${closed ? 'text-slate-600!' : ''}`}>
          <Link to={`/o/${o.id}`} className="after:absolute after:inset-0 after:rounded-2xl focus-visible:ring-0! focus-visible:after:ring-2 focus-visible:after:ring-brand-600">
            {o.title}
          </Link>
          {!o.published && <span className="ml-2 rounded-full bg-amber-100 px-2 py-0.5 align-middle text-xs font-semibold text-amber-900">{tx.list.draft}</span>}
        </H>
        <p className="mt-0.5 text-sm text-slate-600">
          {KINDS[o.kind][lang]}, {o.program}
        </p>
        <ul className="mt-2 flex flex-wrap items-center gap-x-4 gap-y-1 text-sm text-slate-700">
          {place && (
            <li className="inline-flex items-center gap-1.5">
              {o.is_online ? <Globe2 className="h-4 w-4 shrink-0 text-slate-400" aria-hidden="true" /> : <MapPin className="h-4 w-4 shrink-0 text-slate-400" aria-hidden="true" />}
              {place}
            </li>
          )}
          {dates && (
            <li className="hidden items-center gap-1.5 md:inline-flex">
              <CalendarRange className="h-4 w-4 shrink-0 text-slate-400" aria-hidden="true" />
              {dates}
            </li>
          )}
          {age && (
            <li className="inline-flex items-center gap-1.5">
              <UserRound className="h-4 w-4 shrink-0 text-slate-400" aria-hidden="true" />
              {tx.card.age(age[0], age[1])}
            </li>
          )}
          {showCosts && (
            <li>
              <CostNote o={o} />
            </li>
          )}
        </ul>
        {fits && <p className="mt-2 text-sm text-brand-700">{fits}</p>}
        {action && <div className="relative z-10 mt-auto self-start pt-3">{action}</div>}
      </div>
      <RouteCover o={o} className="h-20 w-20 sm:h-32 sm:w-32" />
    </article>
  );
}

/** Cards one under another, each coming into place as it is scrolled to. */
export function RowList({ children }: { children: ReactNode }) {
  return (
    <ul className="space-y-3">
      {Children.map(children, (child, i) => (
        <Rise as="li" delay={Math.min(i, 3) * 50}>
          {child}
        </Rise>
      ))}
    </ul>
  );
}

/** Opportunities along a line of deadlines: one stop per day, soonest first. */
export function DeadlineTimeline({ list, action, fits }: { list: Opportunity[]; action?: (o: Opportunity) => ReactNode; fits?: (o: Opportunity) => string | undefined }) {
  const { tx, lang } = useAppText();
  const days = new Map<string, Opportunity[]>();
  for (const o of list) days.set(o.deadline, [...(days.get(o.deadline) ?? []), o]);
  return (
    <ol>
      {[...days].map(([deadline, items], i) => {
        const [day, month] = dayMonth(deadline, lang);
        const [y, m, d] = deadline.split('-').map(Number);
        const weekday = tx.home.weekdays[new Date(y, m - 1, d).getDay()];
        return (
          <li key={deadline} className="relative pb-6 pl-7 last:pb-0 md:grid md:grid-cols-[8.5rem_minmax(0,1fr)] md:gap-x-12 md:pl-0">
            {/* The line and this day's dot. */}
            <span aria-hidden="true" className={`absolute bottom-0 left-[0.3125rem] top-3 border-l-2 border-dashed border-slate-200 md:left-[10rem] ${i === days.size - 1 ? 'max-md:bottom-6' : ''}`} />
            <span aria-hidden="true" className={`absolute left-0 top-1.5 h-3 w-3 rounded-full ring-4 ring-paper md:left-[9.6875rem] ${DOT[urgency(daysUntil(deadline))]}`} />
            <h3 className="mb-3 flex flex-wrap items-baseline gap-x-2 md:mb-0 md:block md:pr-2">
              <span className="text-lg font-bold text-ink md:block">
                {day} {month}
              </span>
              <span className="text-[0.9375rem] font-normal text-slate-600 md:block">{weekday}</span>
              <DaysLeft deadline={deadline} className="md:mt-1 md:block" />
            </h3>
            <div className="space-y-3">
              {items.map((o) => (
                <Rise key={o.id}>
                  <OpportunityRow o={o} heading="h4" showDate={false} fits={fits?.(o)} action={action?.(o)} />
                </Rise>
              ))}
            </div>
          </li>
        );
      })}
    </ol>
  );
}
