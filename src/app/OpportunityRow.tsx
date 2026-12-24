import { Children, type ReactNode } from 'react';
import { Link } from 'react-router-dom';
import { CalendarCheck, CalendarRange, CircleCheck, Globe2, MapPin } from 'lucide-react';
import { useLang } from '../i18n';
import { KIND_LOOK } from '../lib/kinds';
import { Rise } from '../lib/motion';
import { KINDS } from './taxonomy';
import { useAppText } from './text';
import { DeadlineChip, ProgramLogo } from './ui';
import type { Opportunity } from './types';
import { dayMonth, daysUntil, formatRange, isOpenEnded } from './util';

/** Within a week. The one thing yellow stands for in lists. */
export const isSoon = (deadline: string) => {
  const d = daysUntil(deadline);
  return d >= 0 && d <= 7;
};

export function DaysLeft({ deadline, className = '' }: { deadline: string; className?: string }) {
  const { tx } = useAppText();
  return <span className={`whitespace-nowrap text-sm font-semibold ${isSoon(deadline) ? 'text-amber-800' : 'text-slate-600'} ${className}`}>{tx.daysLeft(daysUntil(deadline))}</span>;
}

/** A date as a small leaf: yellow within a week, white otherwise. A calendar with a tick when there is no deadline. */
export function DateTile({ deadline, className = '' }: { deadline: string; className?: string }) {
  const { lang } = useLang();
  if (isOpenEnded(deadline)) {
    return (
      <span className={`flex h-14 w-14 shrink-0 items-center justify-center rounded-xl bg-emerald-100 text-emerald-800 ${className}`}>
        <CalendarCheck className="h-6 w-6" aria-hidden="true" />
      </span>
    );
  }
  const [day, month] = dayMonth(deadline, lang);
  return (
    <span className={`flex h-14 w-14 shrink-0 flex-col items-center justify-center rounded-xl leading-none ${isSoon(deadline) ? 'bg-sun text-[#1a1a1a]' : 'bg-white text-ink shadow-card'} ${className}`}>
      <span className="text-xl font-bold">{day}</span>
      <span className="mt-1 text-xs font-medium">{month.slice(0, 3)}</span>
    </span>
  );
}

const fact = 'inline-flex items-center gap-1.5';

type RowProps = { o: Opportunity; fits?: string; action?: ReactNode; heading?: 'h2' | 'h3' | 'h4'; showDate?: boolean; children?: ReactNode };

/**
 * One opportunity, the same everywhere: who runs it, the name, where, when, what kind, who pays.
 * The whole row is the link. Where the card is wide enough, the logo stands in a column of its own.
 */
export function OpportunityRow({ o, fits, action, heading: H = 'h3', showDate = true, children }: RowProps) {
  const { tx, lang } = useAppText();
  const closed = daysUntil(o.deadline) < 0;
  const place = o.is_online ? tx.list.online : [o.city, o.country].filter(Boolean).join(', ');
  const dates = formatRange(o.start_date, o.end_date, lang);
  const { Icon } = KIND_LOOK[o.kind];
  return (
    <article className="group relative grid grid-cols-[minmax(0,1fr)_auto] gap-x-2 p-4 transition-colors duration-150 hover:bg-slate-50 @xl:grid-cols-[8.5rem_minmax(0,1fr)_auto] @xl:gap-x-5 @xl:px-5">
      <ProgramLogo program={o.program} className="self-center justify-self-start @xl:row-span-2 @xl:h-9 @xl:max-w-32 @xl:self-start" />
      <div className="relative z-10 -my-2 -mr-2 flex min-h-11 items-center justify-end @xl:order-3 @xl:-my-1.5">{action}</div>
      <div className="col-span-2 mt-2 min-w-0 @xl:order-2 @xl:col-span-1 @xl:mt-0">
        <H className={`text-base font-semibold leading-snug sm:text-[1.0625rem] ${closed ? 'text-slate-600!' : ''}`}>
          <Link to={`/o/${o.id}`} className="after:absolute after:inset-0 focus-visible:ring-0! focus-visible:after:rounded-2xl focus-visible:after:ring-2 focus-visible:after:ring-inset focus-visible:after:ring-brand-600">
            {o.title}
          </Link>
          {!o.published && <span className="ml-2 rounded-full bg-amber-100 px-2 py-0.5 align-middle text-xs font-semibold text-amber-900">{tx.list.draft}</span>}
        </H>
        <ul className="mt-1.5 flex flex-wrap items-center gap-x-4 gap-y-1 text-sm text-slate-600">
          {place && (
            <li className={fact}>
              {o.is_online ? <Globe2 className="h-4 w-4 shrink-0" aria-hidden="true" /> : <MapPin className="h-4 w-4 shrink-0" aria-hidden="true" />}
              {place}
            </li>
          )}
          {dates && (
            <li className={fact}>
              <CalendarRange className="h-4 w-4 shrink-0" aria-hidden="true" />
              {dates}
            </li>
          )}
          {/* "Online" is already said by the place. */}
          {!(o.is_online && o.kind === 'online') && (
            <li className={fact}>
              <Icon className="h-4 w-4 shrink-0" aria-hidden="true" />
              {KINDS[o.kind][lang]}
            </li>
          )}
          {o.costs === 'full' && (
            <li className={`${fact} font-medium text-emerald-700`}>
              <CircleCheck className="h-4 w-4 shrink-0" aria-hidden="true" />
              {tx.card.costs.full}
            </li>
          )}
        </ul>
        {(showDate || fits) && (
          <p className="mt-2.5 flex flex-wrap items-center gap-x-3 gap-y-1.5 text-sm text-slate-600">
            {showDate && <DeadlineChip deadline={o.deadline} withDate />}
            {fits}
          </p>
        )}
        {children && <div className="relative z-10 mt-3">{children}</div>}
      </div>
    </article>
  );
}

/** Rows in one white card, with hairlines between them. */
export function RowList({ children }: { children: ReactNode }) {
  return (
    <ul className="@container card divide-y divide-line overflow-hidden">
      {Children.map(children, (child) => (
        <li>{child}</li>
      ))}
    </ul>
  );
}

/** Opportunities by the day they close, soonest first: the date once, then everything that closes on it. Those without a deadline come last. `reveal`: they come up while scrolling (landing page). */
export function DeadlineTimeline({ list, action, fits, reveal = false }: { list: Opportunity[]; reveal?: boolean; action?: (o: Opportunity) => ReactNode; fits?: (o: Opportunity) => string | undefined }) {
  const { tx, lang } = useAppText();
  const days = new Map<string, Opportunity[]>();
  for (const o of list) days.set(o.deadline, [...(days.get(o.deadline) ?? []), o]);
  return (
    <ol className="space-y-6">
      {[...days].map(([deadline, items]) => {
        const always = isOpenEnded(deadline);
        const [day, month] = dayMonth(deadline, lang);
        const [y, m, d] = deadline.split('-').map(Number);
        const group = (
          <>
            <div className="mb-2.5 flex items-center justify-between gap-3">
              <h3 className="flex items-baseline gap-2 text-base font-semibold text-ink">
                {always ? (
                  tx.alwaysOpen
                ) : (
                  <>
                    {day} {month}
                    <span className="text-sm font-normal text-slate-600">{tx.home.weekdays[new Date(y, m - 1, d).getDay()].toLowerCase()}</span>
                  </>
                )}
              </h3>
              {always ? <span className="text-sm text-slate-600">{tx.noDeadline}</span> : <DeadlineChip deadline={deadline} />}
            </div>
            <RowList>
              {items.map((o) => (
                <OpportunityRow key={o.id} o={o} heading="h4" showDate={false} fits={fits?.(o)} action={action?.(o)} />
              ))}
            </RowList>
          </>
        );
        return <li key={deadline}>{reveal ? <Rise>{group}</Rise> : group}</li>;
      })}
    </ol>
  );
}
