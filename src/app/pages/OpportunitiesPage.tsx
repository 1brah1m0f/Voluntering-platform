import { useEffect, useMemo, useRef, useState } from 'react';
import { Link, useSearchParams } from 'react-router-dom';
import { BookmarkPlus, Search, SlidersHorizontal, X } from 'lucide-react';
import { backend } from '../backend';
import { ONLINE, applyFilters, filterQuery, plain, readFilters } from '../filters';
import { useAuth } from '../AuthContext';
import { BrowseHeader } from '../BrowseHeader';
import { useData } from '../DataContext';
import { OpportunityRow, RowList } from '../OpportunityRow';
import { KINDS } from '../taxonomy';
import { useAppText } from '../text';
import type { Kind, Opportunity, SavedSearch } from '../types';
import { GOOD_MATCH, matchScore } from '../match';
import { Chip, ErrorState, SaveButton, Spinner, inputClass } from '../ui';
import { daysUntil } from '../util';

/** Deadline order is split by how much time is left, so "what do I need to do now" is answered first. */
function byTimeLeft(list: Opportunity[]) {
  const groups: { id: 'thisWeek' | 'thisMonth' | 'later' | 'closed'; items: Opportunity[] }[] = [
    { id: 'thisWeek', items: [] },
    { id: 'thisMonth', items: [] },
    { id: 'later', items: [] },
    { id: 'closed', items: [] },
  ];
  for (const o of list) {
    const d = daysUntil(o.deadline);
    groups[d < 0 ? 3 : d <= 7 ? 0 : d <= 30 ? 1 : 2].items.push(o);
  }
  return groups.filter((g) => g.items.length);
}

export default function OpportunitiesPage() {
  const { tx, lang } = useAppText();
  const { profile } = useAuth();
  const { opportunities, error, reload } = useData();
  const myInterests = profile?.interests ?? [];

  // Filters live in the URL, so they survive opening an opportunity and coming
  // back, and a filtered list can be shared as a link.
  const [params, setParams] = useSearchParams();
  const setParam = (key: string, value: string | null) =>
    setParams(
      (cur) => {
        const next = new URLSearchParams(cur);
        if (value) next.set(key, value);
        else next.delete(key);
        return next;
      },
      { replace: true },
    );
  const flag = (key: string) => params.get(key) === '1';
  const filters = readFilters(params, myInterests);
  const { q: query, forYou, program, kind, country, soon, funded, showClosed } = filters;
  // Members with interests see the best fit first; everyone else by deadline.
  const sortParam = params.get('sort');
  const sort = profile && (sortParam === 'best' || (!sortParam && myInterests.length > 0)) ? 'best' : 'deadline';
  const sheet = useRef<HTMLDialogElement>(null);

  // Saved searches (signed-in users): chips on the dashboard, "Save this search" in the filter bar.
  const [searches, setSearches] = useState<SavedSearch[]>([]);
  const [naming, setNaming] = useState<string | null>(null);
  const [searchMsg, setSearchMsg] = useState<{ ok: boolean; text: string } | null>(null);
  useEffect(() => {
    if (!profile) return;
    backend.listSearches().then(setSearches, (err) => console.error('[searches] load failed', err));
  }, [profile?.id]); // eslint-disable-line react-hooks/exhaustive-deps


  const toggle = (key: string) => () => setParam(key, flag(key) ? null : '1');

  const published = useMemo(() => (opportunities ?? []).filter((o) => o.published), [opportunities]);
  const programs = useMemo(() => [...new Set(published.map((o) => o.program))].sort(), [published]);
  const countries = useMemo(() => [...new Set(published.filter((o) => !o.is_online && o.country).map((o) => o.country))].sort((a, b) => a.localeCompare(b, 'az')), [published]);
  const openCount = published.filter((o) => daysUntil(o.deadline) >= 0).length;

  const q = plain(query).trim();
  const results = applyFilters(published, filters, myInterests);

  // Smart matching: fit score per card, "best match" ordering, and a
  // personal "N new opportunities for you" summary.
  const matches = useMemo(() => (profile ? new Map(published.map((o) => [o.id, matchScore(o, profile)])) : null), [profile, published]);
  const ordered = matches && sort === 'best' ? [...results].sort((a, b) => matches.get(b.id)!.score - matches.get(a.id)!.score || a.deadline.localeCompare(b.deadline)) : results;
  const anyFilter = q || program || kind || country || soon || funded || showClosed || (forYou && myInterests.length > 0);
  const clear = () => setParams({}, { replace: true });
  const currentQuery = filterQuery(params);
  const alreadySaved = searches.some((s) => s.params === currentQuery);
  const suggestName = () =>
    [query.trim(), program, kind ? KINDS[kind][lang] : '', country === ONLINE ? tx.list.online : country].filter(Boolean).join(', ').slice(0, 60) || tx.searches.fallbackName;
  const saveSearch = async () => {
    const name = (naming ?? '').trim() || tx.searches.fallbackName;
    try {
      const s = await backend.saveSearch(name.slice(0, 60), currentQuery);
      setSearches((cur) => [...cur, s]);
      setNaming(null);
      setSearchMsg({ ok: true, text: tx.searches.saved });
      setTimeout(() => setSearchMsg(null), 4000);
    } catch (err) {
      console.error('[searches] save failed', err);
      setSearchMsg({ ok: false, text: searches.length >= 10 ? tx.searches.limit : tx.saveError });
    }
  };
  // What is switched on, in words. Each one can be removed on its own.
  const active = [
    q && { key: 'q', label: `“${query.trim()}”` },
    forYou && { key: 'mine', label: tx.list.forYou },
    funded && { key: 'funded', label: tx.list.fullyFunded },
    soon && { key: 'soon', label: tx.list.closingSoon },
    country && { key: 'country', label: country === ONLINE ? tx.list.online : country },
    kind && { key: 'kind', label: KINDS[kind][lang] },
    program && { key: 'program', label: program },
    showClosed && { key: 'closed', label: tx.list.showClosed },
  ].filter((x) => !!x);

  if (error) return <ErrorState onRetry={reload} />;
  if (!opportunities) return <Spinner label={tx.loading} />;

  const fitText = (o: Opportunity) => {
    const m = matches?.get(o.id);
    // Costs and "online" are already in the row.
    const reasons = (m?.reasons ?? []).filter((r) => r !== 'funded' && r !== 'partlyFunded' && r !== 'online');
    return m && myInterests.length > 0 && m.score >= GOOD_MATCH && reasons.length ? tx.list.fits(reasons.slice(0, 2).map((r) => tx.list.matchReasons[r]).join(', ')) : undefined;
  };
  const rows = (list: Opportunity[]) => (
    <RowList>
      {list.map((o) => (
        <OpportunityRow key={o.id} o={o} fits={fitText(o)} action={<SaveButton id={o.id} withLabel compactOnPhones />} />
      ))}
    </RowList>
  );

  const selects = (
    <>
      <label className="block">
        <span className="mb-1.5 block text-[0.9375rem] font-semibold text-ink">{tx.detail.where}</span>
        <select value={country} onChange={(e) => setParam('country', e.target.value)} className={inputClass}>
          <option value="">{tx.list.allCountries}</option>
          <option value={ONLINE}>{tx.list.online}</option>
          {countries.map((c) => (
            <option key={c} value={c}>
              {c}
            </option>
          ))}
        </select>
      </label>
      <label className="block">
        <span className="mb-1.5 block text-[0.9375rem] font-semibold text-ink">{tx.detail.type}</span>
        <select value={kind} onChange={(e) => setParam('kind', e.target.value)} className={inputClass}>
          <option value="">{tx.list.allKinds}</option>
          {(Object.keys(KINDS) as Kind[]).map((k) => (
            <option key={k} value={k}>
              {KINDS[k][lang]}
            </option>
          ))}
        </select>
      </label>
      <label className="block">
        <span className="mb-1.5 block text-[0.9375rem] font-semibold text-ink">{tx.detail.program}</span>
        <select value={program} onChange={(e) => setParam('program', e.target.value)} className={inputClass}>
          <option value="">{tx.list.allPrograms}</option>
          {programs.map((p) => (
            <option key={p} value={p}>
              {p}
            </option>
          ))}
        </select>
      </label>
    </>
  );
  const checks = (
    [
      ['funded', funded, tx.list.fullyFunded],
      ['soon', soon, tx.list.closingSoon],
      ...(myInterests.length ? [['mine', forYou, tx.list.forYou] as const] : []),
      ['closed', showClosed, tx.list.showClosed],
    ] as const
  ).map(([key, on, label]) => (
    <label key={key} className="flex min-h-11 cursor-pointer items-center gap-3 text-[0.9375rem] text-slate-800 lg:min-h-9">
      <input type="checkbox" checked={on} onChange={toggle(key)} className="h-5 w-5 shrink-0 accent-brand-700" />
      {label}
    </label>
  ));

  return (
    <div>
      <BrowseHeader sub={tx.list.sub(openCount)} />

      <div className="items-start gap-8 lg:grid lg:grid-cols-[15rem_minmax(0,1fr)]">
        {/* Wide screens: filters stay next to the list. */}
        <aside aria-label={tx.list.filters} className="sticky top-24 hidden space-y-5 lg:block">
          {selects}
          <div>{checks}</div>
        </aside>

        <div className="min-w-0">
          <div className="flex gap-2">
            <label className="relative block min-w-0 flex-1">
              <span className="sr-only">{tx.list.search}</span>
              <Search className="pointer-events-none absolute left-3.5 top-1/2 h-5 w-5 -translate-y-1/2 text-slate-500" aria-hidden="true" />
              <input type="search" value={query} onChange={(e) => setParam('q', e.target.value)} placeholder={tx.list.search} className={`${inputClass} min-h-12 pl-11`} />
            </label>
            <button type="button" onClick={() => sheet.current?.showModal()} className="btn-secondary min-h-12! px-4! lg:hidden">
              <SlidersHorizontal className="h-5 w-5" aria-hidden="true" />
              {tx.list.filters}
            </button>
          </div>

          {/* Phones: the two questions everyone asks, without opening the filters. */}
          <div className="mt-3 flex flex-wrap gap-2 lg:hidden">
            <Chip on={funded} onClick={toggle('funded')}>
              {tx.list.fullyFunded}
            </Chip>
            <Chip on={country === ONLINE} onClick={() => setParam('country', country === ONLINE ? null : ONLINE)}>
              {tx.list.online}
            </Chip>
          </div>

          <div className="mt-4 flex min-h-11 flex-wrap items-center justify-between gap-x-4 gap-y-2">
            <p className="font-semibold text-ink" role="status">
              {tx.list.results(results.length)}
            </p>
            {profile && results.length > 1 && (
              <label className="flex items-center gap-2 text-[0.9375rem] text-slate-600">
                {tx.list.sortLabel}
                <select value={sort} onChange={(e) => setParam('sort', e.target.value)} className={`${inputClass} w-auto! py-1.5!`}>
                  <option value="best">{tx.list.sortBest}</option>
                  <option value="deadline">{tx.list.sortDeadline}</option>
                </select>
              </label>
            )}
          </div>

          {active.length > 0 && (
            <ul className="mt-2 flex flex-wrap items-center gap-2">
              {active.map((f) => (
                <li key={f.key}>
                  <button
                    type="button"
                    onClick={() => setParam(f.key, null)}
                    aria-label={tx.list.remove(f.label)}
                    className="inline-flex min-h-9 items-center gap-1.5 rounded-md bg-slate-200 px-2.5 text-sm font-medium text-slate-800 transition-colors hover:bg-slate-300"
                  >
                    {f.label}
                    <X className="h-4 w-4" aria-hidden="true" />
                  </button>
                </li>
              ))}
              <li>
                <button type="button" onClick={clear} className="min-h-9 px-1 text-sm font-semibold text-brand-700 underline underline-offset-4">
                  {tx.list.clear}
                </button>
              </li>
              {profile && currentQuery && !alreadySaved && naming === null && (
                <li className="ml-auto">
                  <button
                    type="button"
                    onClick={() => {
                      setSearchMsg(null);
                      setNaming(suggestName());
                    }}
                    className="inline-flex min-h-9 items-center gap-1.5 text-sm font-semibold text-brand-700 hover:underline"
                  >
                    <BookmarkPlus className="h-4 w-4" aria-hidden="true" />
                    {tx.searches.save}
                  </button>
                </li>
              )}
            </ul>
          )}
          {naming !== null && (
            <form
              onSubmit={(e) => {
                e.preventDefault();
                void saveSearch();
              }}
              className="mt-3 flex flex-wrap items-center gap-2"
            >
              <input autoFocus value={naming} maxLength={60} onChange={(e) => setNaming(e.target.value)} placeholder={tx.searches.namePh} aria-label={tx.searches.namePh} className={`${inputClass} sm:w-72`} />
              <button type="submit" className="btn-primary">
                {tx.searches.saveBtn}
              </button>
              <button type="button" onClick={() => setNaming(null)} className="min-h-11 px-2 font-semibold text-slate-600 hover:text-ink">
                {tx.searches.cancel}
              </button>
            </form>
          )}
          {searchMsg && (
            <p role="status" className={`mt-2 text-sm font-medium ${searchMsg.ok ? 'text-emerald-800' : 'text-rose-700'}`}>
              {searchMsg.text}
            </p>
          )}

          {results.length === 0 ? (
            <div className="mt-3 rounded-2xl border border-line bg-white px-6 py-12 text-center">
              <p className="text-slate-700">{tx.list.empty}</p>
              {active.length > 0 && (
                <button type="button" onClick={clear} className="btn-primary mt-5">
                  {tx.list.clear}
                </button>
              )}
            </div>
          ) : sort === 'best' ? (
            <div className="mt-3">{rows(ordered)}</div>
          ) : (
            <div className="mt-3 space-y-7">
              {byTimeLeft(ordered).map((g) => (
                <section key={g.id} aria-labelledby={`g-${g.id}`}>
                  <h2 id={`g-${g.id}`} className="mb-2.5 text-lg font-bold">
                    {tx.list.groups[g.id]}
                  </h2>
                  {rows(g.items)}
                </section>
              ))}
            </div>
          )}

          {profile && myInterests.length === 0 && (
            <p className="mt-5 text-slate-600">
              {tx.list.noInterests}{' '}
              <Link to="/app/profile" className="font-semibold text-brand-700 underline underline-offset-4">
                {tx.list.pickInterests}
              </Link>
            </p>
          )}
        </div>
      </div>

      {/* Phones: filters open over the list, and the button says how many results they leave. */}
      <dialog
        ref={sheet}
        aria-label={tx.list.filters}
        onClick={(e) => e.target === e.currentTarget && sheet.current?.close()}
        className="m-0 mt-auto max-h-[85dvh] w-full max-w-none animate-[sheet-up_0.2s_ease-out] rounded-t-2xl bg-white p-0 text-slate-700 backdrop:bg-[#14252b]/50 lg:hidden"
      >
        <div className="flex max-h-[85dvh] flex-col">
          <div className="flex items-center justify-between border-b border-line px-4 py-2">
            <h2 className="text-lg font-bold">{tx.list.filters}</h2>
            <button type="button" onClick={() => sheet.current?.close()} aria-label={tx.close} className="flex h-11 w-11 items-center justify-center rounded-lg hover:bg-slate-100">
              <X className="h-5 w-5" aria-hidden="true" />
            </button>
          </div>
          <div className="space-y-4 overflow-y-auto p-4">
            {selects}
            <div>{checks}</div>
          </div>
          <div className="flex gap-2 border-t border-line p-4 pb-[calc(1rem+env(safe-area-inset-bottom))]">
            {anyFilter && (
              <button type="button" onClick={clear} className="btn-secondary px-4!">
                {tx.list.clear}
              </button>
            )}
            <button type="button" onClick={() => sheet.current?.close()} className="btn-primary flex-1">
              {tx.list.show(results.length)}
            </button>
          </div>
        </div>
      </dialog>
    </div>
  );
}
