import { Link } from 'react-router-dom';
import { OpportunityRow, RowList } from '../app/OpportunityRow';
import type { Opportunity } from '../app/types';
import { useLang } from '../i18n';

const SHOWN = 6;

/** The real list, soonest deadline first, overlapping the search band. */
export default function OpenNow({ open }: { open: Opportunity[] | null }) {
  const { t } = useLang();
  return (
    <section aria-labelledby="open-title" className="container-x relative -mt-14 sm:-mt-16">
      <div className="rounded-2xl border border-line bg-white">
        <div className="flex flex-wrap items-baseline justify-between gap-x-6 gap-y-1 px-4 pb-4 pt-5 sm:px-5 sm:pt-6">
          <h2 id="open-title" className="text-xl font-bold sm:text-2xl">
            {t.open.title}
          </h2>
          {open && open.length > 0 && <p className="text-slate-600">{t.open.count(open.length)}</p>}
        </div>
        {open === null ? (
          <div className="space-y-px border-t border-line" role="status" aria-label={t.open.loading}>
            {[0, 1, 2].map((i) => (
              <div key={i} className="flex gap-5 px-5 py-5">
                <span className="h-16 w-16 rounded-lg bg-slate-100" />
                <span className="flex-1 space-y-2 pt-1">
                  <span className="block h-4 w-2/3 rounded bg-slate-100" />
                  <span className="block h-4 w-1/3 rounded bg-slate-100" />
                </span>
              </div>
            ))}
          </div>
        ) : open.length === 0 ? (
          <p className="border-t border-line px-5 py-10 text-center text-slate-600">{t.open.empty}</p>
        ) : (
          <div className="[&>ul]:rounded-none [&>ul]:border-x-0">
            <RowList>
              {open.slice(0, SHOWN).map((o) => (
                <OpportunityRow key={o.id} o={o} />
              ))}
            </RowList>
          </div>
        )}
        <div className="p-4 sm:p-5">
          <Link to="/app" className="btn-secondary w-full sm:w-auto">
            {open && open.length > SHOWN ? t.open.all(open.length) : t.open.browse}
          </Link>
        </div>
      </div>
    </section>
  );
}
