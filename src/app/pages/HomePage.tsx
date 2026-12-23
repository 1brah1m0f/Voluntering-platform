import { useMemo } from 'react';
import { Link } from 'react-router-dom';
import { InstallCard } from '../../components/InstallPrompt';
import { useAuth } from '../AuthContext';
import { prepProgress } from '../checklist';
import { useData } from '../DataContext';
import { HackathonHomeSection } from '../hackathons/HackathonHomeSection';
import { matchScore } from '../match';
import { NotesMini } from '../Notes';
import { OpportunityRow, RowList } from '../OpportunityRow';
import { ageFit } from '../personal';
import { useAppText } from '../text';
import { ErrorState, SaveButton, Spinner } from '../ui';
import { daysUntil } from '../util';

function Heading({ id, title, to, link }: { id: string; title: string; to?: string; link?: string }) {
  return (
    <div className="mb-3 flex flex-wrap items-baseline justify-between gap-x-4 gap-y-1">
      <h2 id={id} className="text-xl font-bold">
        {title}
      </h2>
      {to && (
        <Link to={to} className="inline-flex min-h-9 items-center font-semibold text-brand-700 underline-offset-4 hover:underline">
          {link}
        </Link>
      )}
    </div>
  );
}

/** /app/home: what is due on your list, then what to look at next. Everything else is one tap away in the menu. */
export default function HomePage() {
  const { tx } = useAppText();
  const { profile } = useAuth();
  const { opportunities, saved, error, reload } = useData();

  const interests = profile?.interests ?? [];
  const prefs = profile?.prefs ?? {};
  const published = useMemo(() => (opportunities ?? []).filter((o) => o.published), [opportunities]);
  const open = published.filter((o) => daysUntil(o.deadline) >= 0);
  const matches = useMemo(() => (profile ? new Map(published.map((o) => [o.id, matchScore(o, profile)])) : null), [profile, published]);

  if (error) return <ErrorState onRetry={reload} />;
  if (!opportunities || !profile || !matches) return <Spinner label={tx.loading} />;

  const mine = open.filter((o) => saved.get(o.id)?.status === 'saved').sort((a, b) => a.deadline.localeCompare(b.deadline));
  const fits = interests.length ? open.filter((o) => o.interests.some((i) => interests.includes(i))).length : 0;
  // Picks: what the profile says the user wants, best match or soonest first.
  const picks = open
    .filter((o) => {
      const age = ageFit(o, prefs.birth_year);
      return (
        !saved.has(o.id) &&
        (interests.length === 0 || o.interests.some((i) => interests.includes(i))) &&
        (!prefs.kinds?.length || prefs.kinds.includes(o.kind)) &&
        (!prefs.funded_only || o.costs === 'full') &&
        age !== 'young' &&
        age !== 'old'
      );
    })
    .sort((a, b) => (interests.length ? matches.get(b.id)!.score - matches.get(a.id)!.score : 0) || a.deadline.localeCompare(b.deadline))
    .slice(0, 5);
  const firstName = profile.full_name.trim().split(/\s+/)[0] ?? '';

  return (
    <div>
      <h1 className="page-title">{tx.dash.hello(firstName)}</h1>
      <p className="mt-1 text-slate-600">{tx.dash.sub(open.length, fits)}</p>

      <div className="mt-6 grid items-start gap-8 lg:grid-cols-[minmax(0,1fr)_19rem] lg:gap-10">
        <div className="min-w-0 space-y-9">
          <section aria-labelledby="due-title">
            <Heading id="due-title" title={tx.dash.upcoming} to={saved.size ? '/app/tracker' : undefined} link={tx.dash.allTracked} />
            {mine.length === 0 ? (
              <p className="rounded-2xl border border-line bg-white px-5 py-5 text-slate-700">{tx.dash.upcomingEmpty}</p>
            ) : (
              <RowList>
                {mine.slice(0, 3).map((o) => {
                  const prep = prepProgress(o, saved.get(o.id)?.checklist);
                  return <OpportunityRow key={o.id} o={o} fits={tx.dash.prep(prep.done, prep.total)} />;
                })}
              </RowList>
            )}
          </section>

          {profile.is_admin && prefs.discovery_mode === 'both' && <HackathonHomeSection />}

          <section aria-labelledby="picks-title">
            <Heading id="picks-title" title={interests.length ? tx.list.picked : tx.list.allTitle} to="/app" link={tx.list.seeAll} />
            {picks.length === 0 ? (
              <p className="rounded-2xl border border-line bg-white px-5 py-5 text-slate-700">{tx.dash.noPicks}</p>
            ) : (
              <RowList>
                {picks.map((o) => (
                  <OpportunityRow key={o.id} o={o} action={<SaveButton id={o.id} withLabel />} />
                ))}
              </RowList>
            )}
            {interests.length === 0 && (
              <p className="mt-4 text-slate-600">
                {tx.list.noInterests}{' '}
                <Link to="/app/profile" className="font-semibold text-brand-700 underline underline-offset-4">
                  {tx.list.pickInterests}
                </Link>
              </p>
            )}
          </section>
        </div>

        <aside className="min-w-0 space-y-6">
          <NotesMini />
          <InstallCard />
        </aside>
      </div>
    </div>
  );
}
