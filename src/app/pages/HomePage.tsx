import { useEffect, useRef, useState } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import { ArrowRight, CircleCheck } from 'lucide-react';
import { InstallCard } from '../../components/InstallPrompt';
import { GUIDES } from '../../content/guides';
import { useLang } from '../../i18n';
import { useAuth } from '../AuthContext';
import { backend } from '../backend';
import { prepItems } from '../checklist';
import { useData } from '../DataContext';
import { applyFilters, readFilters } from '../filters';
import { HackathonHomeSection } from '../hackathons/HackathonHomeSection';
import { NotesMini } from '../Notes';
import { OpportunityRow, RowList } from '../OpportunityRow';
import { BandSearch, Heading, MapCard, QuizCard } from '../panels';
import { useAppText } from '../text';
import type { Opportunity, SavedItem, SavedSearch } from '../types';
import { DeadlineChip, ErrorState, SaveButton, Spinner } from '../ui';
import { dayMonth, daysUntil, isOpenEnded } from '../util';

const COPY = {
  az: {
    next: 'Növbəti addımın', inList: (n: number) => `Siyahıda ${n}`, ready: 'Hazırsan', apply: 'Müraciət et', steps: (d: number, n: number) => `${n} addımdan ${d} hazırdır`,
    days: 'Nə vaxt bağlanır?', calendar: 'Təqvim', nothing: (day: string) => `${day}: heç nə bağlanmır.`, nextDay: (day: string) => `Növbəti: ${day}`, more: (n: number) => `Daha ${n} fürsət`,
    day: (date: string, n: number) => `${date}, ${n ? `${n} fürsət bağlanır` : 'heç nə bağlanmır'}`,
    searches: 'Axtarışların', found: (n: number) => `${n} fürsət`, fresh: (n: number) => `${n} yeni`, read: 'Oxumağa dəyər', all: 'Hamısı', open: (n: number) => `${n} açıq fürsət var`,
  },
  en: {
    next: 'Your next step', inList: (n: number) => `${n} on your list`, ready: 'You are ready', apply: 'Apply', steps: (d: number, n: number) => `${d} of ${n} steps ready`,
    days: 'What closes when?', calendar: 'Calendar', nothing: (day: string) => `${day}: nothing closes.`, nextDay: (day: string) => `Next: ${day}`, more: (n: number) => `${n} more`,
    day: (date: string, n: number) => `${date}, ${n ? `${n} closing` : 'nothing closes'}`,
    searches: 'Your searches', found: (n: number) => `${n} opportunities`, fresh: (n: number) => `${n} new`, read: 'Worth reading', all: 'All', open: (n: number) => `${n} open opportunities`,
  },
};

const iso = (d: Date) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;

/** /app/home: what to do next, what closes when, and ways into everything else. */
export default function HomePage() {
  const { tx, lang } = useAppText();
  const t = COPY[lang];
  const { profile } = useAuth();
  const { opportunities, saved, error, reload } = useData();
  const navigate = useNavigate();
  const [q, setQ] = useState('');

  if (error) return <ErrorState onRetry={reload} />;
  if (!opportunities || !profile) return <Spinner label={tx.loading} />;

  const open = opportunities.filter((o) => o.published && daysUntil(o.deadline) >= 0).sort((a, b) => a.deadline.localeCompare(b.deadline));
  const dated = open.filter((o) => !isOpenEnded(o.deadline));
  const due = open.filter((o) => saved.get(o.id)?.status === 'saved');
  const firstName = profile.full_name.trim().split(/\s+/)[0] ?? '';

  return (
    <div>
      <header data-band className="page-band">
        <h1 className="text-2xl font-bold leading-tight text-[#fff] sm:text-3xl">{tx.dash.hello(firstName)}</h1>
        <p className="mt-1 text-[#fff]/85">{t.open(open.length)}</p>
        <div className="mt-4 max-w-2xl">
          <BandSearch value={q} onChange={setQ} onSubmit={() => navigate(q.trim() ? `/app?q=${encodeURIComponent(q.trim())}` : '/app')} placeholder={tx.list.search} />
        </div>
      </header>

      <div className="grid items-start gap-8 lg:grid-cols-[minmax(0,1fr)_21rem]">
        <div className="min-w-0 space-y-8">
          {due.length > 0 && (
            <section aria-labelledby="next-title">
              <Heading id="next-title" title={t.next} to={due.length > 1 ? '/app/tracker' : undefined} link={t.inList(due.length)} />
              <NextStep key={due[0].id} o={due[0]} item={saved.get(due[0].id)!} />
            </section>
          )}
          {dated.length > 0 && (
            <section aria-labelledby="days-title">
              <Heading id="days-title" title={t.days} to="/app/calendar" link={t.calendar} />
              <Days open={dated} />
            </section>
          )}
          <Searches opportunities={opportunities} />
          {profile.is_admin && profile.prefs?.discovery_mode === 'both' && <HackathonHomeSection />}
          <section aria-labelledby="read-title">
            <Heading id="read-title" title={t.read} to="/guides" link={t.all} />
            <ul className="chip-row snap-x gap-3! pb-2 lg:grid! lg:grid-cols-3">
              {GUIDES.filter((g) => g.slug !== 'install-app').slice(0, 3).map((g) => (
                <li key={g.slug} className="w-64 shrink-0 snap-start scroll-ml-4 lg:w-auto">
                  <Link to={`/guides/${g.slug}`} className="card flex h-full flex-col justify-between gap-4 p-4 transition-shadow duration-200 ease-openly hover:shadow-lift">
                    <span className="font-semibold leading-snug text-ink">{g.text[lang].title}</span>
                    <span className="text-sm text-slate-600">{tx.learn.minutes(g.minutes)}</span>
                  </Link>
                </li>
              ))}
            </ul>
          </section>
        </div>

        <aside className="grid min-w-0 items-start gap-4 sm:grid-cols-2 lg:grid-cols-1">
          <MapCard open={open} />
          <div className="space-y-4">
            <QuizCard />
            <NotesMini />
            <InstallCard />
          </div>
        </aside>
      </div>
    </div>
  );
}

/** The nearest deadline on the person's list, and the next thing to do for it, which can be ticked here. */
function NextStep({ o, item }: { o: Opportunity; item: SavedItem }) {
  const { tx, lang } = useAppText();
  const t = COPY[lang];
  const { updateTracking } = useData();
  const steps = prepItems(o);
  const ticked = item.checklist ?? [];
  const done = steps.filter((s) => ticked.includes(s)).length;
  const next = steps.find((s) => !ticked.includes(s));
  const tick = () => updateTracking(o.id, { checklist: [...ticked, next!] }).catch((err) => {
    console.error('[prep] save failed', err);
    alert(tx.saveError);
  });
  return (
    <article className="card relative p-4 transition-shadow duration-200 ease-openly hover:shadow-lift sm:p-5">
      <DeadlineChip deadline={o.deadline} withDate />
      <h3 className="mt-2.5 text-[1.0625rem] font-semibold leading-snug">
        <Link to={`/o/${o.id}`} className="after:absolute after:inset-0 after:rounded-2xl focus-visible:ring-0! focus-visible:after:ring-2 focus-visible:after:ring-brand-600">
          {o.title}
        </Link>
      </h3>
      <div className="mt-3.5 flex items-center gap-1" role="img" aria-label={t.steps(done, steps.length)}>
        {/* One part for each step. */}
        {steps.map((s, i) => (
          <span key={s} className={`h-1.5 flex-1 rounded-full transition-colors duration-300 ${i < done ? 'bg-emerald-600' : 'bg-slate-200'}`} />
        ))}
        <span className="ml-2 text-sm font-semibold tabular-nums text-ink">
          {done}/{steps.length}
        </span>
      </div>
      {next ? (
        <label className="relative z-10 mt-1.5 flex min-h-11 w-fit cursor-pointer items-center gap-3 pr-3 text-[0.9375rem] text-ink">
          <input type="checkbox" checked={false} onChange={tick} className="h-5 w-5 shrink-0 accent-brand-600" />
          {tx.prep.items[next]}
        </label>
      ) : (
        <p className="mt-2 flex min-h-11 items-center gap-2.5 text-[0.9375rem]">
          <CircleCheck className="h-5 w-5 text-emerald-700" aria-hidden="true" />
          {t.ready}
          <span className="ml-auto inline-flex items-center gap-1 font-semibold text-brand-700">
            {t.apply}
            <ArrowRight className="h-4 w-4" aria-hidden="true" />
          </span>
        </p>
      )}
    </article>
  );
}

/** The next weeks as days to press; under them what closes on the chosen one. `open` is by deadline. */
function Days({ open }: { open: Opportunity[] }) {
  const { tx, lang } = useAppText();
  const t = COPY[lang];
  const first = open[0].deadline;
  const [chosen, setChosen] = useState(first);
  const strip = useRef<HTMLUListElement>(null);
  // Three weeks, or up to the first deadline when nothing closes before that.
  const length = daysUntil(first) >= 21 ? daysUntil(first) + 3 : 21;
  const today = new Date();
  const days = Array.from({ length }, (_, i) => new Date(today.getFullYear(), today.getMonth(), today.getDate() + i));
  const closing = open.filter((o) => o.deadline === chosen);
  const after = open.find((o) => o.deadline > chosen);
  const name = (day: string) => dayMonth(day, lang).join(' ');

  useEffect(() => {
    const ul = strip.current;
    const on = ul?.querySelector<HTMLElement>('[aria-pressed=true]');
    if (ul && on) ul.scrollTo({ left: on.offsetLeft - ul.offsetLeft - ul.clientWidth / 2 + on.clientWidth / 2 });
  }, [chosen]);

  return (
    <>
      <ul ref={strip} className="chip-row relative gap-1.5! lg:flex-nowrap! lg:overflow-x-auto!">
        {days.map((d) => {
          const day = iso(d);
          const n = open.filter((o) => o.deadline === day).length;
          const on = day === chosen;
          return (
            <li key={day} className="shrink-0">
              <button
                type="button"
                aria-pressed={on}
                aria-label={t.day(name(day), n)}
                onClick={() => setChosen(day)}
                className={`flex h-[4.25rem] w-12 flex-col items-center justify-center rounded-xl transition-colors duration-150 ${on ? 'bg-brand-600 text-white' : n ? 'bg-white text-ink shadow-card hover:bg-slate-50' : 'text-slate-600 hover:bg-slate-100'}`}
              >
                <span className="text-xs leading-none">{tx.calendar.weekdays[(d.getDay() + 6) % 7]}</span>
                <span className="mt-1 text-lg font-semibold leading-none">{d.getDate()}</span>
                <span className="mt-1.5 flex h-1.5 gap-0.5" aria-hidden="true">
                  {Array.from({ length: Math.min(n, 3) }, (_, i) => (
                    <span key={i} className={`h-1.5 w-1.5 rounded-full ${on ? 'bg-[#fff]' : 'bg-brand-600'}`} />
                  ))}
                </span>
              </button>
            </li>
          );
        })}
      </ul>
      <div key={chosen} className="mt-3 animate-[rise_0.25s_var(--ease-openly)]">
        {closing.length === 0 ? (
          <p className="card flex flex-wrap items-center gap-x-3 px-4 py-3.5 text-[0.9375rem]">
            {t.nothing(name(chosen))}
            {after && (
              <button type="button" onClick={() => setChosen(after.deadline)} className="min-h-9 font-semibold text-brand-700 hover:underline">
                {t.nextDay(name(after.deadline))}
              </button>
            )}
          </p>
        ) : (
          <RowList>
            {closing.slice(0, 3).map((o) => (
              <OpportunityRow key={o.id} o={o} showDate={false} action={<SaveButton id={o.id} plain />} />
            ))}
          </RowList>
        )}
        {closing.length > 3 && (
          <Link to="/app" className="mt-1 flex min-h-11 items-center justify-center font-semibold text-brand-700 hover:underline">
            {t.more(closing.length - 3)}
          </Link>
        )}
      </div>
    </>
  );
}

/** Saved searches with how many match, and how many of those are new since the last look. */
function Searches({ opportunities }: { opportunities: Opportunity[] }) {
  const { lang } = useLang();
  const t = COPY[lang];
  const { profile } = useAuth();
  const [searches, setSearches] = useState<SavedSearch[]>([]);
  useEffect(() => {
    backend.listSearches().then(setSearches, (err) => console.error('[searches] load failed', err));
  }, []);
  if (!searches.length) return null;
  const mine = profile?.interests ?? [];
  return (
    <section aria-labelledby="searches-title">
      <Heading id="searches-title" title={t.searches} />
      <ul className="card divide-y divide-line overflow-hidden">
        {searches.map((s) => {
          const found = applyFilters(opportunities.filter((o) => o.published), readFilters(new URLSearchParams(s.params), mine), mine);
          const fresh = found.filter((o) => o.created_at > s.last_seen_at).length;
          return (
            <li key={s.id}>
              <Link to={`/app?${s.params}`} onClick={() => void backend.markSearchSeen(s.id).catch((err) => console.error('[searches] seen failed', err))} className="flex min-h-14 items-center gap-3 px-4 py-2.5 transition-colors hover:bg-slate-50">
                <span className="min-w-0 flex-1 truncate font-medium text-ink">{s.name}</span>
                <span className="text-sm text-slate-600">{t.found(found.length)}</span>
                {fresh > 0 && <span className="text-sm font-semibold text-emerald-700">{t.fresh(fresh)}</span>}
              </Link>
            </li>
          );
        })}
      </ul>
    </section>
  );
}
