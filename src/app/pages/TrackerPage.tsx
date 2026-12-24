import { useState } from 'react';
import { Link } from 'react-router-dom';
import { ChevronDown, Trash2 } from 'lucide-react';
import { useData } from '../DataContext';
import { STATUSES, STATUS_ORDER } from '../taxonomy';
import { useAppText } from '../text';
import { prepProgress } from '../checklist';
import type { Status } from '../types';
import { OpportunityRow, RowList } from '../OpportunityRow';
import { StoryOffer } from '../story/StoryOffer';
import { Chip, ErrorState, Spinner, statusClass } from '../ui';

/** /app/tracker: everything on the person's list and where each application stands. */
export default function TrackerPage() {
  const { tx, lang } = useAppText();
  const { opportunities, saved, setStatus, unsave, error, reload } = useData();
  const [tab, setTab] = useState<Status | 'all'>('all');
  const [news, setNews] = useState<{ id: string; status: Status } | null>(null);

  if (error) return <ErrorState onRetry={reload} />;
  if (!opportunities) return <Spinner label={tx.loading} />;

  const rows = opportunities
    .filter((o) => saved.has(o.id))
    .map((o) => ({ o, item: saved.get(o.id)! }))
    .sort((a, b) => a.o.deadline.localeCompare(b.o.deadline));
  const count = (s: Status | 'all') => (s === 'all' ? rows.length : rows.filter((r) => r.item.status === s).length);
  // The last one of a status may just have moved on.
  const shown = count(tab) ? tab : 'all';
  const visible = shown === 'all' ? rows : rows.filter((r) => r.item.status === shown);

  const run = async (fn: () => Promise<void>) => {
    try {
      await fn();
    } catch (err) {
      console.error('[tracker] update failed', err);
      alert(tx.saveError);
    }
  };

  return (
    <div className="mx-auto max-w-4xl">
      <h1 className="page-title">{tx.tracker.title}</h1>
      <p className="mt-1 text-slate-600">{tx.tracker.sub}</p>

      {rows.length === 0 ? (
        <div className="card mt-6 px-6 py-12 text-center">
          <p className="text-slate-700">{tx.tracker.empty}</p>
          <Link to="/app" className="btn-primary mt-5">
            {tx.tracker.emptyCta}
          </Link>
        </div>
      ) : (
        <>
          <ul className="chip-row mt-4">
            {(['all', ...STATUS_ORDER] as const).filter((s) => count(s) > 0).map((s) => (
              <li key={s} className="shrink-0">
                <Chip on={shown === s} onClick={() => setTab(s)}>
                  {s === 'all' ? tx.tracker.all : STATUSES[s][lang]} <span className="tabular-nums">{count(s)}</span>
                </Chip>
              </li>
            ))}
          </ul>

          <div className="mt-3">
            <RowList>
              {visible.map(({ o, item }) => {
                const prep = prepProgress(o, item.checklist);
                const waiting = item.status === 'saved';
                return (
                  // Once applied, the deadline no longer matters.
                  <OpportunityRow
                    key={o.id}
                    o={o}
                    showDate={waiting}
                    fits={waiting ? tx.dash.prep(prep.done, prep.total) : undefined}
                    action={
                      <button
                        type="button"
                        onClick={() => confirm(tx.tracker.confirmRemove(o.title)) && run(() => unsave(o.id))}
                        aria-label={`${tx.detail.remove}: ${o.title}`}
                        title={tx.detail.remove}
                        className="flex h-11 w-11 items-center justify-center rounded-full text-slate-500 transition-colors hover:bg-rose-50 hover:text-rose-700"
                      >
                        <Trash2 className="h-5 w-5" aria-hidden="true" />
                      </button>
                    }
                  >
                    <span className="relative inline-flex">
                      <select
                        value={item.status}
                        onChange={(e) => {
                          const status = e.target.value as Status;
                          void run(async () => {
                            await setStatus(o.id, status);
                            setNews({ id: o.id, status });
                          });
                        }}
                        aria-label={`${tx.detail.status}: ${o.title}`}
                        className={`min-h-11 cursor-pointer appearance-none rounded-full pl-4 pr-10 text-[0.9375rem] font-semibold ${statusClass(item.status)}`}
                      >
                        {STATUS_ORDER.map((s) => (
                          <option key={s} value={s}>
                            {STATUSES[s][lang]}
                          </option>
                        ))}
                      </select>
                      <ChevronDown className="pointer-events-none absolute right-3.5 top-1/2 h-4 w-4 -translate-y-1/2" aria-hidden="true" />
                    </span>
                    {news?.id === o.id && (
                      <div className="mt-3">
                        <StoryOffer o={o} status={news.status} onClose={() => setNews(null)} />
                      </div>
                    )}
                  </OpportunityRow>
                );
              })}
            </RowList>
          </div>
        </>
      )}
    </div>
  );
}
