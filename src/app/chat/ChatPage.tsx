import { useEffect, useMemo, useRef, useState, type FormEvent } from 'react';
import { Link } from 'react-router-dom';
import { ArrowUp, ArrowUpRight, BookOpen, RotateCcw } from 'lucide-react';
import { useAiInfo } from '../AiTools';
import { useAuth } from '../AuthContext';
import { backend } from '../backend';
import { useData } from '../DataContext';
import { OpportunityRow, RowList } from '../OpportunityRow';
import { useAppText } from '../text';
import type { Opportunity } from '../types';
import { ErrorState, SaveButton, Spinner } from '../ui';
import { daysUntil } from '../util';
import { answerFromList, recommend, suggestions, type Reply, type Wish } from './templates';

const COPY = {
  az: {
    title: 'Birlikdə proqram tapaq', sub: (n: number) => `Ölkəni, mövzunu, ayı və ya yaşını yaz. Cavablar ${n} açıq fürsətə əsaslanır.`,
    ask: 'Bunları soruşa bilərsən', ph: 'Sualını yaz…', send: 'Göndər', clear: 'Söhbəti təmizlə', wait: 'Cavab hazırlanır…', log: 'Söhbət', byAi: 'Cavabı AI yazıb, vacib məlumatı rəsmi səhifədə yoxla',
  },
  en: {
    title: 'Let’s find a programme together', sub: (n: number) => `Name a country, topic, month or your age. Answers come from ${n} open opportunities.`,
    ask: 'You can ask', ph: 'Type your question…', send: 'Send', clear: 'Clear the conversation', wait: 'Preparing an answer…', log: 'Conversation', byAi: 'Written by AI; check what matters on the official page',
  },
};

type Line = { mine: string } | (Pick<Reply, 'text' | 'ids' | 'next' | 'link' | 'source'> & { mine?: undefined });
type Talk = { lines: Line[]; wish: Wish; turn: number };
const EMPTY: Talk = { lines: [], wish: {}, turn: 0 };
const KEY = 'openly_chat';

// Kept while the tab is open, so opening an opportunity and coming back doesn't lose the conversation.
function remembered(): Talk {
  try {
    const t = JSON.parse(sessionStorage.getItem(KEY) ?? '') as Talk;
    return Array.isArray(t.lines) ? t : EMPTY;
  } catch {
    return EMPTY;
  }
}

/** /app/chat: questions about what is open now, answered at once from the list; the AI on the server helps with the rest. */
export default function ChatPage() {
  const { tx, lang } = useAppText();
  const t = COPY[lang];
  const { userId, profile } = useAuth();
  const { opportunities, saved, error, reload } = useData();
  const ai = useAiInfo(!!userId);
  const [talk, setTalk] = useState<Talk>(remembered);
  const [draft, setDraft] = useState('');
  const [busy, setBusy] = useState(false);
  const asked = useRef<HTMLParagraphElement>(null);
  const field = useRef<HTMLInputElement>(null);
  // Another first suggestion on every visit.
  const [start] = useState(() => Math.floor(Math.random() * 60));

  const open = useMemo(() => (opportunities ?? []).filter((o) => o.published && daysUntil(o.deadline) >= 0).sort((a, b) => a.deadline.localeCompare(b.deadline)), [opportunities]);

  useEffect(() => {
    try {
      sessionStorage.setItem(KEY, JSON.stringify({ ...talk, lines: talk.lines.slice(-30) }));
    } catch {
      /* Private mode: the conversation lives as long as the page. */
    }
    // The last question goes to the top, so the answer is read from its beginning.
    asked.current?.scrollIntoView({ block: 'start', behavior: window.matchMedia('(prefers-reduced-motion: reduce)').matches ? 'auto' : 'smooth' });
  }, [talk]);

  if (error) return <ErrorState onRetry={reload} />;
  if (!opportunities) return <Spinner label={tx.loading} />;

  const shown = talk.lines.flatMap((l) => (l.mine === undefined ? l.ids : []));
  const ask = async (question: string) => {
    const text = question.trim().slice(0, 500);
    if (!text || busy) return;
    setDraft('');
    const turn = talk.turn + 1;
    const lines: Line[] = [...talk.lines, { mine: text }];
    const reply = answerFromList({ question: text, lang, open, saved, profile, before: talk.wish, shown, turn: turn + start });
    const finish = (line: Line) => setTalk({ lines: [...lines, line], wish: reply.wish, turn });
    const ready = { text: reply.text, ids: reply.ids, next: reply.next, link: reply.link, source: reply.source };
    if (reply.sure || !ai?.configured) return finish(ready);
    // No template fits: the AI is asked, and if it can't answer either, the template's own words stay.
    setBusy(true);
    setTalk({ ...talk, lines });
    try {
      const messages = lines.slice(-11).map((l) => (l.mine === undefined ? { role: 'assistant' as const, text: l.text.slice(0, 3000) } : { role: 'user' as const, text: l.mine }));
      const { result } = await backend.ai({ action: 'chat', lang, messages });
      const r = result as { answer: string; opportunity_ids?: string[]; follow_up?: string[] };
      finish({ text: r.answer, ids: r.opportunity_ids ?? [], next: (r.follow_up ?? []).slice(0, 3), source: t.byAi });
    } catch (err) {
      console.error('[chat] AI failed', err);
      finish(ready);
    } finally {
      setBusy(false);
    }
  };
  const submit = (e: FormEvent) => {
    e.preventDefault();
    void ask(draft);
    field.current?.focus();
  };
  const rows = (ids: string[]) => {
    const found = ids.map((id) => opportunities.find((o) => o.id === id)).filter((o): o is Opportunity => !!o);
    return (
      found.length > 0 && (
        <div className="mt-3">
          <RowList>
            {found.map((o) => (
              <OpportunityRow key={o.id} o={o} action={<SaveButton id={o.id} plain />} />
            ))}
          </RowList>
        </div>
      )
    );
  };
  const first = recommend({ question: '', lang, open, saved, profile, turn: start });
  const last = talk.lines.at(-1);

  return (
    <div className="mx-auto flex min-h-[calc(100dvh-4rem-var(--tabbar)-2.75rem)] max-w-3xl flex-col sm:min-h-[calc(100dvh-4rem-var(--tabbar)-3.5rem)]">
      <header className="flex items-start justify-between gap-3">
        <div>
          <h1 className="page-title">{t.title}</h1>
          <p className="mt-1.5 text-slate-600">{t.sub(open.length)}</p>
        </div>
        {talk.lines.length > 0 && (
          <button type="button" onClick={() => setTalk({ ...EMPTY, turn: talk.turn })} aria-label={t.clear} title={t.clear} className="flex h-11 w-11 shrink-0 items-center justify-center rounded-full text-slate-600 transition-colors hover:bg-slate-200">
            <RotateCcw className="h-5 w-5" aria-hidden="true" />
          </button>
        )}
      </header>

      <div className="flex-1 pb-6">
        {talk.lines.length === 0 && (
          <>
            {first && (
              <div className="mt-5">
                <p className="leading-relaxed text-ink">{first.text}</p>
                {rows([first.item.id])}
              </div>
            )}
            <h2 className="mb-2.5 mt-7 text-lg font-bold">{t.ask}</h2>
            <ul className="grid gap-2 sm:grid-cols-2">
              {suggestions(open, lang, { saved, turn: start }).slice(0, 6).map((s) => (
                <li key={s}>
                  <button type="button" onClick={() => void ask(s)} className="card flex min-h-13 w-full items-center justify-between gap-3 px-4 text-left font-medium text-ink transition-colors hover:bg-slate-50">
                    {s}
                    <ArrowUpRight className="h-5 w-5 shrink-0 text-brand-600" aria-hidden="true" />
                  </button>
                </li>
              ))}
            </ul>
          </>
        )}

        <div role="log" aria-label={t.log} aria-live="polite" className="mt-5 space-y-5">
          {talk.lines.map((l, i) =>
            l.mine !== undefined ? (
              <p key={i} ref={i >= talk.lines.length - 2 ? asked : undefined} className="ml-auto w-fit max-w-[85%] scroll-mt-20 rounded-2xl rounded-br-md bg-brand-600 px-4 py-2.5 text-white wrap-break-word">
                {l.mine}
              </p>
            ) : (
              <div key={i} className="animate-[rise_0.25s_var(--ease-openly)]">
                <p className="whitespace-pre-line leading-relaxed text-ink">{l.text}</p>
                {rows(l.ids)}
                {l.link && (
                  <Link to={l.link.to} className="card mt-3 flex min-h-13 items-center gap-3 px-4 py-2.5 font-medium text-ink transition-colors hover:bg-slate-50">
                    <BookOpen className="h-5 w-5 shrink-0 text-brand-600" aria-hidden="true" />
                    <span className="flex-1">{l.link.label}</span>
                    <ArrowUpRight className="h-5 w-5 shrink-0 text-brand-600" aria-hidden="true" />
                  </Link>
                )}
                {l.ids.length > 0 && l.source && <p className="mt-2 text-sm text-slate-600">{l.source}</p>}
              </div>
            ),
          )}
          {busy && (
            <p role="status" className="text-slate-600">
              {t.wait}
            </p>
          )}
        </div>
        {last && last.mine === undefined && !busy && (
          <ul className="mt-4 flex flex-wrap gap-2">
            {last.next.map((s) => (
              <li key={s}>
                <button type="button" onClick={() => void ask(s)} className="min-h-10 rounded-full bg-white px-4 text-left text-[0.9375rem] font-medium text-ink shadow-card transition-colors hover:bg-slate-50">
                  {s}
                </button>
              </li>
            ))}
          </ul>
        )}
      </div>

      {/* Stays above the tab bar; the page scrolls under it. */}
      <form onSubmit={submit} className="sticky bottom-[calc(var(--tabbar)+env(safe-area-inset-bottom))] z-20 -mx-4 -mb-6 border-t border-line bg-white px-4 py-2.5 sm:mx-0 sm:mb-0 sm:rounded-2xl sm:border-0 sm:p-2 sm:shadow-soft md:bottom-4">
        <div className="flex items-center gap-2">
          <input
            ref={field}
            value={draft}
            onChange={(e) => setDraft(e.target.value)}
            maxLength={500}
            autoComplete="off"
            enterKeyHint="send"
            placeholder={t.ph}
            aria-label={t.ph}
            className="h-12 min-w-0 flex-1 rounded-full bg-slate-100 px-5 text-base text-ink placeholder:text-slate-500 focus-visible:ring-2!"
          />
          <button type="submit" disabled={!draft.trim() || busy} aria-label={t.send} title={t.send} className="flex h-12 w-12 shrink-0 items-center justify-center rounded-full bg-brand-600 text-white transition duration-150 ease-openly hover:bg-brand-700 active:scale-[0.94] disabled:opacity-35">
            <ArrowUp className="h-5 w-5" aria-hidden="true" />
          </button>
        </div>
      </form>
    </div>
  );
}
