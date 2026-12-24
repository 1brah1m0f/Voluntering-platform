import { useEffect, useState } from 'react';
import { Link, useParams, useSearchParams } from 'react-router-dom';
import { ArrowLeft, BookOpen, Building2, CalendarRange, ExternalLink, Images, Users, Wifi } from 'lucide-react';
import { ProgramQuestions } from '../ProgramQuestions';
import { AiTools, useAiInfo } from '../AiTools';
import { GUIDES } from '../../content/guides';
import { programPageByName } from '../../content/programs';
import { ShareCard } from '../ShareTools';
import { useAuth } from '../AuthContext';
import { HOME } from '../filters';
import { useData } from '../DataContext';
import { ageText, detailsOf, statedAges } from '../details';
import { ListingText } from '../ListingText';
import { DateTile, OpportunityRow, RowList } from '../OpportunityRow';
import { StoryDialog } from '../story/StoryDialog';
import { StoryOffer } from '../story/StoryOffer';
import { storiesAbout } from '../story/draw';
import { COSTS, INTERESTS, KINDS, STATUSES, STATUS_ORDER, type InterestId } from '../taxonomy';
import { useAppText } from '../text';
import type { Opportunity, Peer, Status } from '../types';
import { prepItems, tripItems, type PrepItem, type TripItem } from '../checklist';
import { ageFit, ageRange, countryFlag, durationDays } from '../personal';
import { Avatar, Chip, ErrorState, ProgramLogo, SaveButton, Spinner, inputClass } from '../ui';
import { backend } from '../backend';
import { daysUntil, formatDate, formatRange, isOpenEnded } from '../util';

export default function DetailPage() {
  const { id = '' } = useParams();
  const { tx, lang } = useAppText();
  const { opportunities, saved, save, unsave, setStatus, error, reload } = useData();
  const { userId, profile } = useAuth();
  const ai = useAiInfo(!!profile);
  const [busy, setBusy] = useState(false);
  const [news, setNews] = useState<Status | null>(null);
  const [story, setStory] = useState(false);
  const [params, setParams] = useSearchParams();
  const tab = params.get('tab') === 'letter' || params.get('tab') === 'review' ? (params.get('tab') as 'letter' | 'review') : 'about';
  // Mount the AI tools on first visit and keep them, so drafts survive tab switches.
  const [aiOpened, setAiOpened] = useState(tab !== 'about');
  const openTab = (t: typeof tab) => {
    if (t !== 'about') setAiOpened(true);
    setParams(t === 'about' ? {} : { tab: t }, { replace: true });
  };

  // "Did you apply?": after the user opens the official page and comes back,
  // offer to mark the opportunity as applied. The flag survives a reload.
  const applyKey = `openly_apply_${id}`;
  const [askApplied, setAskApplied] = useState(false);
  useEffect(() => {
    const check = () => {
      if (document.visibilityState !== 'visible') return;
      try {
        if (sessionStorage.getItem(applyKey)) setAskApplied(true);
      } catch {
        /* storage blocked */
      }
    };
    check();
    document.addEventListener('visibilitychange', check);
    window.addEventListener('focus', check);
    return () => {
      document.removeEventListener('visibilitychange', check);
      window.removeEventListener('focus', check);
    };
  }, [applyKey]);
  const closeApplied = () => {
    setAskApplied(false);
    try {
      sessionStorage.removeItem(applyKey);
    } catch {
      /* storage blocked */
    }
  };

  if (error) return <ErrorState onRetry={reload} />;
  if (!opportunities) return <Spinner label={tx.loading} />;
  const o = opportunities.find((x) => x.id === id);

  const back = (
    <Link to="/app" className="min-h-10 inline-flex items-center gap-1.5 text-sm font-semibold text-slate-600 hover:text-brand-700">
      <ArrowLeft className="h-4 w-4" aria-hidden="true" />
      {tx.back}
    </Link>
  );

  if (!o) {
    return (
      <div>
        {back}
        <p className="mt-10 card px-6 py-14 text-center text-slate-700">{tx.detail.notFound}</p>
      </div>
    );
  }

  const item = saved.get(o.id);
  const changeStatus = async (s: Status) => {
    setBusy(true);
    try {
      await setStatus(o.id, s);
      setNews(s);
    } catch (err) {
      console.error('[status] failed', err);
      alert(tx.saveError);
    } finally {
      setBusy(false);
    }
  };

  const remove = async () => {
    if ((item?.note?.trim() || item?.checklist?.length || item?.status !== 'saved') && !confirm(tx.tracker.confirmRemove(o.title))) return;
    try {
      await unsave(o.id);
    } catch (err) {
      console.error('[unsave] failed', err);
      alert(tx.saveError);
    }
  };

  const onApplyClick = () => {
    if (!userId || (item && item.status !== 'saved')) return;
    try {
      sessionStorage.setItem(applyKey, '1');
    } catch {
      /* storage blocked */
    }
  };
  const markApplied = async () => {
    closeApplied();
    setBusy(true);
    try {
      if (!item && !(await save(o.id))) return; // free-plan limit dialog is shown
      await setStatus(o.id, 'applied');
      setNews('applied');
    } catch (err) {
      console.error('[status] failed', err);
      alert(tx.saveError);
    } finally {
      setBusy(false);
    }
  };
  const showApplied = askApplied && !!userId && (!item || item.status === 'saved');

  const atHome = o.country === HOME;
  const age = ageRange(o);
  const place = o.is_online ? tx.list.online : [o.city, o.country].filter(Boolean).join(', ');
  const days = durationDays(o);
  const tile = 'flex h-14 w-14 shrink-0 items-center justify-center rounded-xl bg-white text-ink shadow-card';
  const facts = [
    ...(atHome && o.costs === 'unknown' ? [] : [{ label: tx.detail.costs, value: COSTS[o.costs][lang], strong: o.costs === 'full' }]),
    ...(age ? [{ label: tx.detail.age, value: statedAges(o.description) ? ageText(age, lang) : tx.card.age(age[0], age[1]) }] : []),
    { label: tx.detail.type, value: KINDS[o.kind][lang] },
    ...(o.organizer && o.organizer !== o.program ? [{ label: tx.detail.organizer, value: o.organizer }] : []),
    ...(o.interests.length ? [{ label: tx.detail.interests, value: o.interests.map((i) => INTERESTS[i as InterestId]?.[lang] ?? i).join(', ') }] : []),
  ];

  const programPage = programPageByName(o.program);
  // The kind-specific guides first, then the general ones (e.g. the motivation letter).
  // Nobody needs a visa or a sending organisation at home.
  const guides = [...GUIDES].filter((g) => g.kinds.includes(o.kind) && !(atHome && ['visa-documents', 'sending-organisation'].includes(g.slug))).sort((a, b) => a.kinds.length - b.kinds.length).slice(0, 2);

  const tabs = [
    { id: 'about' as const, label: tx.detail.about },
    { id: 'letter' as const, label: tx.ai.tabLetter },
    { id: 'review' as const, label: tx.ai.tabReview },
  ];
  // The writing tools appear only where they work (or when a link opened one directly).
  const showTabs = ai?.configured === true || tab !== 'about';
  const closed = daysUntil(o.deadline) < 0;
  const applyLink = (className: string) => (
    <a href={o.url} target="_blank" rel="noopener noreferrer" onClick={onApplyClick} className={`btn-primary ${className}`}>
      {tx.detail.apply}
      <ExternalLink className="h-4 w-4 shrink-0" aria-hidden="true" />
    </a>
  );
  const appliedQuestion = (
    <div role="status">
      <p className="font-semibold text-ink">{tx.applied.question}</p>
      <div className="mt-2.5 flex gap-2">
        <button type="button" onClick={markApplied} className="btn-primary flex-1 px-3!">
          {tx.applied.yes}
        </button>
        <button type="button" onClick={closeApplied} className="btn-secondary px-4!">
          {tx.applied.no}
        </button>
      </div>
    </div>
  );

  return (
    <div>
      <div className="flex items-center justify-between gap-3">
        {back}
        {/* Phones: the card with the other ways to share is far down the page. */}
        <button
          type="button"
          onClick={() => setStory(true)}
          className="inline-flex min-h-10 items-center gap-2 rounded-full bg-white px-4 text-sm font-semibold text-ink shadow-card transition-colors hover:bg-brand-50 lg:hidden"
        >
          <Images className="h-4.5 w-4.5 text-brand-700" aria-hidden="true" />
          {tx.share.storyShort}
        </button>
      </div>
      {story && <StoryDialog stories={storiesAbout(o, lang)} onClose={() => setStory(false)} />}
      <header className="mt-2">
        {programPage ? (
          <Link to={`/programs/${programPage.slug}`} aria-label={o.program} className="inline-flex min-h-11 items-center">
            <ProgramLogo program={o.program} className="h-9! max-w-44!" />
          </Link>
        ) : (
          <ProgramLogo program={o.program} className="h-9! w-fit max-w-44!" />
        )}
        <h1 className="page-title mt-2.5 max-w-4xl">{o.title}</h1>
      </header>

      {/* What decides whether to read on: when it closes, when it happens, where. */}
      <ul className="mt-5 grid gap-x-8 gap-y-3.5 sm:grid-cols-[repeat(3,auto)] sm:justify-start">
        <li className="flex items-center gap-3.5">
          <DateTile deadline={o.deadline} />
          <span>
            <span className="block font-semibold text-ink">{tx.daysLeft(daysUntil(o.deadline))}</span>
            <span className="block text-sm text-slate-600">{isOpenEnded(o.deadline) ? tx.alwaysOpenHint : tx.card.until(formatDate(o.deadline, lang))}</span>
          </span>
        </li>
        {(o.start_date || o.end_date) && (
          <li className="flex items-center gap-3.5">
            <span className={tile}>
              <CalendarRange className="h-6 w-6" aria-hidden="true" />
            </span>
            <span>
              <span className="block font-semibold text-ink">{formatRange(o.start_date, o.end_date, lang)}</span>
              {days !== null && <span className="block text-sm text-slate-600">{tx.detail.lasts(days)}</span>}
            </span>
          </li>
        )}
        {place && (
          <li className="flex items-center gap-3.5">
            <span className={tile}>{o.is_online ? <Wifi className="h-6 w-6" aria-hidden="true" /> : <span aria-hidden="true" className="text-2xl leading-none">{countryFlag(o.country)}</span>}</span>
            <span>
              <span className="block font-semibold text-ink">{o.is_online ? tx.list.online : o.city || o.country}</span>
              {!o.is_online && o.city && <span className="block text-sm text-slate-600">{o.country}</span>}
            </span>
          </li>
        )}
      </ul>

      <div className="mt-6 grid items-start gap-x-8 gap-y-5 lg:grid-cols-[minmax(0,1fr)_21rem] lg:grid-rows-[auto_1fr]">
        <section aria-label={tx.detail.status} className={`card p-4 sm:p-5 lg:col-start-2 lg:row-start-1 ${item ? '' : 'max-lg:hidden'}`}>
          {/* Phones get these buttons in the bar at the bottom of the screen instead. */}
          <div className="hidden space-y-2 lg:block">
            {showApplied ? appliedQuestion : applyLink('w-full')}
            {!item && <SaveButton id={o.id} withLabel className="w-full" />}
          </div>
          {item && (
            <div className="lg:mt-5 lg:border-t lg:border-line lg:pt-4">
              <h2 className="text-base font-semibold">{tx.detail.status}</h2>
              <div className="mt-2.5 flex flex-wrap gap-2">
                {STATUS_ORDER.map((s) => (
                  <Chip key={s} on={item.status === s} onClick={() => !busy && item.status !== s && void changeStatus(s)}>
                    {STATUSES[s][lang]}
                  </Chip>
                ))}
              </div>
            </div>
          )}
          {news && (
            <div className="mt-3">
              <StoryOffer o={o} status={news} onClose={() => setNews(null)} />
            </div>
          )}
          <p className="mt-3 text-sm text-slate-600">{closed ? tx.detail.closedHint : tx.detail.applyHint}</p>
        </section>

        <aside className="order-2 space-y-5 lg:order-none lg:col-start-2 lg:row-start-2">
          {item && (
            <section className="card p-4 sm:p-5">
              <PrepChecklist o={o} checklist={item.checklist ?? []} note={item.note ?? ''} trip={item.status === 'accepted'} />
              <button type="button" onClick={remove} className="mt-3 min-h-11 text-[0.9375rem] font-medium text-slate-600 underline underline-offset-4 hover:text-rose-700">
                {tx.detail.remove}
              </button>
            </section>
          )}
          {item?.status === 'accepted' && <AcceptedPeers opportunityId={o.id} sharing={item.share_contact === true} />}
          <ShareCard o={o} />
        </aside>

        <div className="order-1 min-w-0 lg:order-none lg:col-start-1 lg:row-span-2 lg:row-start-1">
          {showTabs && (
            <div role="tablist" aria-label={o.title} className="mb-5 flex gap-1 overflow-x-auto border-b border-line">
              {tabs.map(({ id: t, label }) => (
                <button
                  key={t}
                  type="button"
                  role="tab"
                  aria-selected={tab === t}
                  onClick={() => openTab(t)}
                  className={`-mb-px min-h-11 shrink-0 whitespace-nowrap border-b-2 px-3 text-[0.9375rem] font-semibold transition-colors ${
                    tab === t ? 'border-brand-700 text-brand-700' : 'border-transparent text-slate-600 hover:text-ink'
                  }`}
                >
                  {label}
                </button>
              ))}
            </div>
          )}
          {aiOpened && (
            <div hidden={tab === 'about'}>
              <AiTools opportunityId={o.id} tool={tab === 'review' ? 'review' : 'letter'} />
            </div>
          )}
          <div hidden={tab !== 'about'}>
            <h2 className="sr-only">{tx.detail.about}</h2>
            <dl className="card divide-y divide-line px-4 sm:px-5">
              {facts.map(({ label, value, strong }) => (
                <div key={label} className="grid grid-cols-[6.5rem_1fr] gap-3 py-3 sm:grid-cols-[9rem_1fr]">
                  <dt className="text-slate-600">{label}</dt>
                  <dd className={`font-semibold ${strong ? 'text-emerald-800' : 'text-ink'}`}>{value}</dd>
                </div>
              ))}
            </dl>
            {userId && <AgeHint o={o} birthYear={profile?.prefs?.birth_year} />}
            {o.description && <ListingText details={detailsOf(o.description)} />}
            {o.sending_org && <SendingOrg name={o.sending_org} contact={o.sending_org_contact ?? ''} />}
            {guides.length > 0 && (
              <div className="mt-8">
                <h2 className="text-lg font-bold">{tx.learn.useful}</h2>
                <ul className="mt-2">
                  {guides.map((g) => (
                    <li key={g.slug}>
                      <Link to={`/guides/${g.slug}`} className="inline-flex min-h-11 items-center gap-2.5 font-medium text-brand-700 underline-offset-4 hover:underline">
                        <BookOpen className="h-5 w-5 shrink-0" aria-hidden="true" />
                        {g.text[lang].title}
                      </Link>
                    </li>
                  ))}
                </ul>
              </div>
            )}
          </div>
        </div>
      </div>

      <ProgramQuestions key={o.id} scope={`opportunity:${o.id}`} />

      <SimilarOpportunities current={o} />

      {/* Phones: the main action stays in reach, and "did you apply?" is asked here, where it is seen. */}
      <div className="sticky bottom-[calc(var(--tabbar,0px)+0.75rem)] z-30 mt-6 rounded-2xl bg-white p-2.5 shadow-soft lg:hidden">
        {showApplied ? (
          appliedQuestion
        ) : (
          <div className="flex gap-2">
            {applyLink('flex-1 px-3!')}
            <SaveButton id={o.id} className="px-4!" />
          </div>
        )}
      </div>
    </div>
  );
}

/**
 * For users accepted to this opportunity: opt in to share your contact with the
 * others who were accepted, and see theirs (only people who opted in too).
 */
function AcceptedPeers({ opportunityId, sharing }: { opportunityId: string; sharing: boolean }) {
  const { tx } = useAppText();
  const { setShareContact } = useData();
  const [peers, setPeers] = useState<Peer[] | null>(null);
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    if (!sharing) return setPeers(null);
    let live = true;
    backend
      .acceptedPeers(opportunityId)
      .then((p) => live && setPeers(p))
      .catch((err) => {
        console.error('[peers] load failed', err);
        if (live) setPeers([]);
      });
    return () => {
      live = false;
    };
  }, [opportunityId, sharing]);

  const toggle = async () => {
    setBusy(true);
    try {
      await setShareContact(opportunityId, !sharing);
    } catch (err) {
      console.error('[peers] share toggle failed', err);
      alert(tx.saveError);
    } finally {
      setBusy(false);
    }
  };

  return (
    <section className="rounded-2xl border border-emerald-200 bg-emerald-50/50 p-4">
      <h2 className="flex items-center gap-2 font-bold text-emerald-900">
        <Users className="h-4 w-4" aria-hidden="true" />
        {tx.peers.title}
      </h2>
      <p className="mt-1 text-sm text-slate-600">{tx.peers.sub}</p>
      <label className="mt-3 flex cursor-pointer items-start gap-3">
        <input type="checkbox" checked={sharing} disabled={busy} onChange={toggle} className="mt-0.5 h-5 w-5 shrink-0 accent-emerald-600" />
        <span className="text-sm font-semibold text-slate-800">{tx.peers.share}</span>
      </label>
      {sharing && peers === null && <p className="mt-3 text-sm text-slate-500">{tx.loading}</p>}
      {sharing && peers?.length === 0 && <p className="mt-3 text-sm text-slate-600">{tx.peers.none}</p>}
      {sharing && peers && peers.length > 0 && (
        <ul className="mt-3 space-y-2">
          {peers.map((p) => (
            <li key={p.email} className="flex items-center gap-3 rounded-xl bg-white p-2.5 ring-1 ring-emerald-100">
              <Avatar profile={p} className="h-9 w-9 text-xs" />
              <div className="min-w-0">
                <p className="truncate text-sm font-bold text-slate-900">{p.full_name || p.email}</p>
                {(p.headline || p.country) && <p className="truncate text-xs text-slate-500">{p.headline || p.country}</p>}
                <a href={`mailto:${p.email}`} className="block truncate text-xs font-semibold text-brand-700 hover:underline">
                  {p.email}
                </a>
              </div>
            </li>
          ))}
        </ul>
      )}
    </section>
  );
}

/** The usual age limits for this kind of programme, checked against the profile's year of birth. */
function AgeHint({ o, birthYear }: { o: Opportunity; birthYear?: number }) {
  const { tx, lang } = useAppText();
  const range = ageRange(o);
  if (!range) return null;
  const label = range[1] === null ? tx.age.plus(range[0]) : `${range[0]}–${range[1]}`;
  const fit = ageFit(o, birthYear);
  if (fit === 'ok') return null; // the facts above already say it
  if (fit === 'young' || fit === 'old') {
    return <p className="mt-3 rounded-lg bg-amber-100 px-4 py-3 text-[0.9375rem] font-medium text-amber-950">{statedAges(o.description) ? tx.age.stated(ageText(range, lang)) : tx.age[fit](label)}</p>;
  }
  return (
    <Link to="/app/profile" className="mt-3 inline-block text-[0.9375rem] font-medium text-brand-700 underline-offset-4 hover:underline">
      {tx.age.unknown(label)}
    </Link>
  );
}

/** Youth exchanges: who in Azerbaijan the application goes through, and how to reach them. */
function SendingOrg({ name, contact }: { name: string; contact: string }) {
  const { tx } = useAppText();
  const c = contact.trim();
  const href = c.includes('@')
    ? `mailto:${c}`
    : /^https?:\/\//i.test(c)
      ? c
      : /^www\./i.test(c)
        ? `https://${c}`
        : /^\+?[\d\s()-]{7,}$/.test(c)
          ? `tel:${c.replace(/[\s()-]/g, '')}`
          : null;
  return (
    <div className="mt-6 flex items-start gap-3 rounded-2xl bg-brand-50 p-4 sm:p-5">
      <Building2 className="mt-0.5 h-5 w-5 shrink-0 text-brand-700" aria-hidden="true" />
      <div className="min-w-0">
        <p className="text-[0.9375rem] text-brand-900">{tx.detail.sendingOrg}</p>
        <p className="mt-0.5 font-bold text-slate-900">{name}</p>
        {c && (
          <p className="mt-1 text-sm text-slate-600">
            {tx.detail.sendingOrgHint}{' '}
            {href ? (
              <a href={href} target={href.startsWith('http') ? '_blank' : undefined} rel="noopener noreferrer" className="break-all font-semibold text-brand-700 hover:underline">
                {c}
              </a>
            ) : (
              <span className="font-semibold text-slate-800">{c}</span>
            )}
          </p>
        )}
      </div>
    </div>
  );
}

/**
 * Application prep for a tracked opportunity: tick the steps, keep a private note.
 * Once accepted (`trip`), the steps become getting ready for the trip.
 */
function PrepChecklist({ o, checklist, note, trip }: { o: Opportunity; checklist: string[]; note: string; trip: boolean }) {
  const { tx } = useAppText();
  const { updateTracking } = useData();
  const [draft, setDraft] = useState(note);
  const [noteSaved, setNoteSaved] = useState(false);
  const items: (PrepItem | TripItem)[] = trip ? tripItems(o) : prepItems(o);
  const label = (i: PrepItem | TripItem) => (trip ? tx.trip.items[i as TripItem] : tx.prep.items[i as PrepItem]);
  const done = items.filter((i) => checklist.includes(i)).length;

  const toggle = async (i: PrepItem | TripItem) => {
    const next = checklist.includes(i) ? checklist.filter((x) => x !== i) : [...checklist, i];
    try {
      await updateTracking(o.id, { checklist: next });
    } catch (err) {
      console.error('[prep] save failed', err);
      alert(tx.saveError);
    }
  };

  const saveNote = async () => {
    if (draft === note) return;
    try {
      await updateTracking(o.id, { note: draft.trim() });
      setNoteSaved(true);
      setTimeout(() => setNoteSaved(false), 2000);
    } catch (err) {
      console.error('[prep] note save failed', err);
      alert(tx.saveError);
    }
  };

  return (
    <div>
      <div className="flex items-center justify-between gap-2">
        <p className="font-semibold text-ink">{trip ? tx.trip.title : tx.prep.title}</p>
        <span className="text-[0.9375rem] font-semibold tabular-nums text-slate-600">
          {done}/{items.length}
        </span>
      </div>
      <ul className="mt-1.5">
        {items.map((i) => (
          <li key={i}>
            <label className="flex min-h-10 cursor-pointer items-center gap-3 text-[0.9375rem]">
              <input type="checkbox" checked={checklist.includes(i)} onChange={() => toggle(i)} className="h-5 w-5 shrink-0 accent-brand-700" />
              <span className={checklist.includes(i) ? 'text-slate-500 line-through' : 'text-slate-800'}>{label(i)}</span>
            </label>
          </li>
        ))}
      </ul>
      <label className="mt-4 block font-semibold text-ink" htmlFor={`note-${o.id}`}>
        {tx.prep.note}
      </label>
      <textarea
        id={`note-${o.id}`}
        rows={3}
        maxLength={1000}
        value={draft}
        onChange={(e) => setDraft(e.target.value)}
        onBlur={saveNote}
        placeholder={tx.prep.notePh}
        className={`${inputClass} mt-1.5 resize-y`}
      />
      {noteSaved && (
        <p role="status" className="mt-1 text-xs font-medium text-emerald-700">
          {tx.prep.noteSaved}
        </p>
      )}
    </div>
  );
}

/** Up to three other open opportunities on the same topics (or of the same kind / programme). */
function SimilarOpportunities({ current }: { current: Opportunity }) {
  const { tx } = useAppText();
  const { opportunities } = useData();
  const similar = (opportunities ?? [])
    .filter((o) => o.id !== current.id && o.published && daysUntil(o.deadline) >= 0)
    .map((o) => ({
      o,
      score: 2 * o.interests.filter((i) => current.interests.includes(i)).length + (o.kind === current.kind ? 1 : 0) + (o.program === current.program ? 1 : 0),
    }))
    .filter((x) => x.score > 0)
    .sort((a, b) => b.score - a.score || a.o.deadline.localeCompare(b.o.deadline))
    .slice(0, 3);
  if (!similar.length) return null;

  return (
    <section aria-labelledby="similar-title" className="mt-12">
      <h2 id="similar-title" className="mb-3 text-xl font-bold">
        {tx.similar.title}
      </h2>
      <RowList>
        {similar.map(({ o }) => (
          <OpportunityRow key={o.id} o={o} action={<SaveButton id={o.id} plain />} />
        ))}
      </RowList>
    </section>
  );
}
