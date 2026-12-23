import { useState } from 'react';
import { Link } from 'react-router-dom';
import { Trash2 } from 'lucide-react';
import { useData } from '../DataContext';
import { STATUSES, STATUS_ORDER } from '../taxonomy';
import { useAppText } from '../text';
import { prepProgress } from '../checklist';
import type { Status } from '../types';
import { DateTile, DaysLeft } from '../OpportunityRow';
import { ErrorState, Spinner, statusClass } from '../ui';

export default function TrackerPage() {
  const { tx, lang } = useAppText();
  const { opportunities, saved, setStatus, unsave, error, reload } = useData();
  const [tab, setTab] = useState<Status | 'all'>('all');

  if (error) return <ErrorState onRetry={reload} />;
  if (!opportunities) return <Spinner label={tx.loading} />;

  const rows = opportunities
    .filter((o) => saved.has(o.id))
    .map((o) => ({ o, item: saved.get(o.id)! }))
    .sort((a, b) => a.o.deadline.localeCompare(b.o.deadline));
  const visible = tab === 'all' ? rows : rows.filter((r) => r.item.status === tab);

  const run = async (fn: () => Promise<void>) => {
    try {
      await fn();
    } catch (err) {
      console.error('[tracker] update failed', err);
      alert(tx.saveError);
    }
  };

  return (
    <div>
      <h1 className="page-title">{tx.tracker.title}</h1>
      <p className="mt-1 text-slate-600">{tx.tracker.sub}</p>

      {rows.length === 0 ? (
        <div className="mt-6 rounded-2xl border border-line bg-white px-6 py-12 text-center">
          <p className="text-slate-700">{tx.tracker.empty}</p>
          <Link to="/app" className="btn-primary mt-5">
            {tx.tracker.emptyCta}
          </Link>
        </div>
      ) : (
        <>
          {/* Phones: the tabs wrap onto a second row instead of scrolling out of sight. */}
          <div role="tablist" className="mt-5 flex flex-wrap gap-2">
            {(['all', ...STATUS_ORDER] as const).map((s) => {
              const n = s === 'all' ? rows.length : rows.filter((r) => r.item.status === s).length;
              if (n === 0) return null;
              return (
                <button
                  key={s}
                  role="tab"
                  type="button"
                  aria-selected={tab === s}
                  onClick={() => setTab(s)}
                  className={`min-h-10 rounded-full border px-4 text-[0.9375rem] font-medium transition-colors ${
                    tab === s ? 'border-brand-700 bg-brand-700 text-white' : 'border-slate-300 bg-white text-slate-700 hover:border-brand-600 hover:text-brand-700'
                  }`}
                >
                  {s === 'all' ? tx.tracker.all : STATUSES[s][lang]} <span className="tabular-nums">{n}</span>
                </button>
              );
            })}
          </div>

          <ul className="mt-4 divide-y divide-line rounded-2xl border border-line bg-white">
            {visible.map(({ o, item }) => {
              const prep = prepProgress(o, item.checklist);
              return (
                <li key={o.id} className="flex flex-wrap items-start gap-x-4 gap-y-3 px-4 sm:items-center sm:gap-x-5 py-4 sm:flex-nowrap sm:px-5">
                  <DateTile deadline={o.deadline} />
                  <div className="min-w-0 flex-1">
                    <Link to={`/o/${o.id}`} className="text-[1.0625rem] font-semibold leading-snug text-ink hover:text-brand-700">
                      {o.title}
                    </Link>
                    <p className="mt-0.5 text-sm text-slate-600">{o.program}</p>
                    <p className="mt-1.5 flex flex-wrap gap-x-4 gap-y-1 text-sm">
                      {/* Once applied, the deadline no longer matters. */}
                      {item.status === 'saved' && (
                        <>
                          <DaysLeft deadline={o.deadline} />
                          <span className="text-slate-600">{tx.dash.prep(prep.done, prep.total)}</span>
                        </>
                      )}
                    </p>
                  </div>
                  <div className="flex w-full items-center gap-2 sm:w-auto">
                    <select
                      value={item.status}
                      onChange={(e) => run(() => setStatus(o.id, e.target.value as Status))}
                      aria-label={tx.detail.status}
                      className={`min-h-11 flex-1 rounded-full border border-transparent px-4 text-[0.9375rem] font-semibold sm:flex-none ${statusClass(item.status)}`}
                    >
                      {STATUS_ORDER.map((s) => (
                        <option key={s} value={s}>
                          {STATUSES[s][lang]}
                        </option>
                      ))}
                    </select>
                    <button
                      type="button"
                      onClick={() => confirm(tx.tracker.confirmRemove(o.title)) && run(() => unsave(o.id))}
                      aria-label={tx.detail.remove}
                      title={tx.detail.remove}
                      className="flex h-11 w-11 items-center justify-center rounded-lg text-slate-500 transition-colors hover:bg-rose-50 hover:text-rose-700"
                    >
                      <Trash2 className="h-5 w-5" aria-hidden="true" />
                    </button>
                  </div>
                </li>
              );
            })}
          </ul>
        </>
      )}
    </div>
  );
}
