import { useState, type ReactNode } from 'react';
import { Link } from 'react-router-dom';
import { CalendarCheck, CircleHelp, ExternalLink, Globe2, MapPin, UserRound } from 'lucide-react';
import { LOCAL_CHECKED, LOCAL_PROGRAMS, isPortal, localDetails, type LocalProgram } from '../../content/local';
import { programLogo } from '../../lib/programs';
import { useData } from '../DataContext';
import { OpportunityRow, RowList } from '../OpportunityRow';
import { ListingText } from '../ListingText';
import { ageText, agesIn } from '../details';
import { Heading } from '../panels';
import { StoryButton } from '../story/StoryButton';
import { storiesAboutProgram } from '../story/draw';
import { COSTS, INTERESTS, type InterestId } from '../taxonomy';
import { useAppText } from '../text';
import type { Opportunity } from '../types';
import { Chip, DeadlineChip, ErrorState, ProgramLogo, SaveButton, Spinner } from '../ui';
import { OPEN_ENDED, daysUntil, formatDate } from '../util';
import { BackLink } from './LearnPages';

const accepts = (p: LocalProgram) => p.status === 'rolling' || (p.status === 'open' && daysUntil(p.deadline!) >= 0);

/** The opening that a programme has now, if it has one. */
export const openingOf = (p: LocalProgram, list: Opportunity[] | null) =>
  accepts(p) ? list?.find((o) => o.published && o.program === p.name && daysUntil(o.deadline) >= 0) : undefined;

function useFacts() {
  const { tx, lang } = useAppText();
  return (p: LocalProgram) => {
    const ages = agesIn(p.requirements);
    return {
      age: ages && ageText(ages, lang),
      place: p.online ? tx.list.online : p.city || (p.regions ? tx.local.places : tx.local.everywhere),
    };
  };
}

function Row({ p, to }: { p: LocalProgram; to: string }) {
  const { age, place } = useFacts()(p);
  const fact = 'inline-flex items-center gap-1.5';
  return (
    <article className="group relative grid gap-x-5 p-4 transition-colors duration-150 hover:bg-slate-50 @xl:grid-cols-[8.5rem_minmax(0,1fr)] @xl:px-5">
      {programLogo(p.name) ? <ProgramLogo program={p.name} className="mb-2 h-9! self-center justify-self-start @xl:mb-0 @xl:self-start" /> : <span className="max-@xl:hidden" />}
      <div className="min-w-0">
        <h3 className="text-base font-semibold leading-snug sm:text-[1.0625rem]">
          <Link to={to} className="after:absolute after:inset-0 focus-visible:ring-0! focus-visible:after:rounded-2xl focus-visible:after:ring-2 focus-visible:after:ring-inset focus-visible:after:ring-brand-600">
            {p.name}
          </Link>
        </h3>
        <p className="mt-0.5 text-[0.9375rem] text-slate-700">{p.tagline}</p>
        <ul className="mt-2 flex flex-wrap items-center gap-x-4 gap-y-1.5 text-sm text-slate-600">
          {accepts(p) && (
            <li>
              <DeadlineChip deadline={p.deadline ?? OPEN_ENDED} withDate />
            </li>
          )}
          {age && (
            <li className={fact}>
              <UserRound className="h-4 w-4 shrink-0" aria-hidden="true" />
              {age}
            </li>
          )}
          <li className={fact}>
            {p.online ? <Globe2 className="h-4 w-4 shrink-0" aria-hidden="true" /> : <MapPin className="h-4 w-4 shrink-0" aria-hidden="true" />}
            {place}
          </li>
        </ul>
        {!accepts(p) && p.season && <p className="mt-2 text-sm text-slate-600">{p.season}</p>}
      </div>
    </article>
  );
}

/** /programs: every volunteering programme in Azerbaijan, those that take people now first. */
export function LocalProgramsPage() {
  const { tx, lang } = useAppText();
  const { opportunities } = useData();
  const [only, setOnly] = useState<'under18' | 'regions' | null>(null);
  // Only those that say so: no age limit in the text is no promise.
  const young = (p: LocalProgram) => (agesIn(p.requirements)?.[0] || 18) < 18;
  const outside = (p: LocalProgram) => !p.online && p.city !== 'Bakı';
  const list = LOCAL_PROGRAMS.filter((p) => (only === 'under18' ? young(p) : only === 'regions' ? outside(p) : true));
  const now = list.filter(accepts).sort((a, b) => (a.deadline ?? OPEN_ENDED).localeCompare(b.deadline ?? OPEN_ENDED));
  const unsure = list.filter((p) => p.status === 'check');
  const later = list.filter((p) => p.status !== 'check' && !accepts(p));
  const rows = (items: LocalProgram[]): ReactNode => (
    <RowList>
      {items.map((p) => {
        const o = openingOf(p, opportunities);
        return <Row key={p.id} p={p} to={o ? `/o/${o.id}` : `/programs/${p.id}`} />;
      })}
    </RowList>
  );
  return (
    <div>
      <h1 className="page-title">{tx.local.title}</h1>
      <p className="mt-1 max-w-2xl text-slate-600">{tx.local.sub(formatDate(LOCAL_CHECKED, lang))}</p>
      <ul className="chip-row mt-4">
        <li className="shrink-0">
          <Chip on={!only} onClick={() => setOnly(null)}>
            {tx.local.all} <span className="tabular-nums">{LOCAL_PROGRAMS.length}</span>
          </Chip>
        </li>
        <li className="shrink-0">
          <Chip on={only === 'under18'} onClick={() => setOnly(only === 'under18' ? null : 'under18')}>
            {tx.local.under18} <span className="tabular-nums">{LOCAL_PROGRAMS.filter(young).length}</span>
          </Chip>
        </li>
        <li className="shrink-0">
          <Chip on={only === 'regions'} onClick={() => setOnly(only === 'regions' ? null : 'regions')}>
            {tx.local.regions} <span className="tabular-nums">{LOCAL_PROGRAMS.filter(outside).length}</span>
          </Chip>
        </li>
      </ul>
      {now.length > 0 && (
        <section aria-labelledby="now-title" className="mt-6">
          <Heading id="now-title" title={tx.local.now(now.length)} />
          {rows(now)}
        </section>
      )}
      {unsure.length > 0 && (
        <section aria-labelledby="unsure-title" className="mt-9">
          <Heading id="unsure-title" title={tx.local.unsure} />
          <p className="-mt-1 mb-3 text-[0.9375rem] text-slate-600">{tx.local.unsureSub}</p>
          {rows(unsure)}
        </section>
      )}
      {later.length > 0 && (
        <section aria-labelledby="later-title" className="mt-9">
          <Heading id="later-title" title={tx.local.later} />
          <p className="-mt-1 mb-3 text-[0.9375rem] text-slate-600">{tx.local.laterSub}</p>
          {rows(later)}
        </section>
      )}
    </div>
  );
}

/** /programs/:slug of a local programme: what it asks for, also while it takes nobody. */
export function LocalProgramPage({ p }: { p: LocalProgram }) {
  const { tx, lang } = useAppText();
  const { opportunities, error, reload } = useData();
  const { age, place } = useFacts()(p);
  if (error) return <ErrorState onRetry={reload} />;
  if (!opportunities) return <Spinner label={tx.loading} />;
  const opening = openingOf(p, opportunities);
  const facts = [
    [tx.detail.organizer, p.organizer],
    ...(age ? [[tx.detail.age, age]] : []),
    [tx.detail.where, p.regions ?? place],
    ...(p.costs !== 'unknown' ? [[tx.detail.costs, COSTS[p.costs][lang]]] : []),
    ...(p.interests.length ? [[tx.detail.interests, p.interests.map((i) => INTERESTS[i as InterestId]?.[lang] ?? i).join(', ')]] : []),
  ];
  const about = p.info_url ?? p.url;
  return (
    <div>
      <div className="flex items-center justify-between gap-3">
        <BackLink to="/programs" label={tx.local.short} />
        <StoryButton stories={storiesAboutProgram(p, accepts(p), lang)} />
      </div>
      <header className="mt-3">
        {programLogo(p.name) && <ProgramLogo program={p.name} className="mb-3 h-11! w-fit max-w-48!" />}
        <h1 className="page-title">{p.name}</h1>
        <p className="mt-0.5 text-lg text-slate-600">{p.tagline}</p>
      </header>
      <div className="mt-4 flex flex-wrap items-center gap-x-4 gap-y-3">
        {accepts(p) ? (
          <DeadlineChip deadline={p.deadline ?? OPEN_ENDED} withDate />
        ) : (
          <span className="inline-flex items-center gap-1.5 rounded-lg bg-slate-200 px-2 py-1 text-sm font-semibold leading-tight text-slate-700">
            {p.status === 'check' ? <CircleHelp className="h-3.5 w-3.5 shrink-0" aria-hidden="true" /> : <CalendarCheck className="h-3.5 w-3.5 shrink-0" aria-hidden="true" />}
            {p.status === 'check' ? tx.local.check : tx.local.closed}
          </span>
        )}
        {!accepts(p) && p.season && <span className="text-[0.9375rem] text-slate-600">{p.season}</span>}
      </div>
      <a href={p.url} target="_blank" rel="noopener noreferrer" className="btn-primary mt-5">
        {isPortal(p.url) ? tx.local.portal : accepts(p) ? tx.detail.apply : tx.local.follow}
        <ExternalLink className="h-4 w-4 shrink-0" aria-hidden="true" />
      </a>

      <dl className="card mt-6 divide-y divide-line px-4 sm:px-5">
        {facts.map(([label, value]) => (
          <div key={label} className="grid grid-cols-[6.5rem_1fr] gap-3 py-3 sm:grid-cols-[9rem_1fr]">
            <dt className="text-slate-600">{label}</dt>
            <dd className="font-semibold text-ink">{value}</dd>
          </div>
        ))}
      </dl>
      <ListingText details={localDetails(p)} />
      <p className="mt-6 text-sm text-slate-600">
        {tx.local.checked(formatDate(LOCAL_CHECKED, lang))}{' '}
        <a href={about} target="_blank" rel="noopener noreferrer" className="font-semibold text-brand-700 underline underline-offset-4">
          {isPortal(about) ? tx.local.portal : tx.program.official}
        </a>
      </p>
      {opening && (
        <div className="mt-8">
          <Heading title={tx.program.open(1)} />
          <RowList>
            <OpportunityRow o={opening} action={<SaveButton id={opening.id} plain />} />
          </RowList>
        </div>
      )}
    </div>
  );
}
