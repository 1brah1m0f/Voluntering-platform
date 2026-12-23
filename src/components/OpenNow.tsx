import { Link } from 'react-router-dom';
import { DeadlineTimeline } from '../app/OpportunityRow';
import type { Opportunity } from '../app/types';
import { useLang } from '../i18n';

const SHOWN = 5;

/** The real list along its deadlines. */
export default function OpenNow({ open }: { open: Opportunity[] | null }) {
  const { t } = useLang();
  return (
    <section aria-labelledby="open-title" className="container-x max-w-4xl! py-14 sm:py-20">
      <h2 id="open-title" className="section-title">
        {t.open.title}
      </h2>
      {open && open.length > 0 && <p className="mt-2 text-lg text-slate-600">{t.open.count(open.length)}</p>}
      <div className="mt-8">
        {open === null ? (
          <div className="space-y-3" role="status" aria-label={t.open.loading}>
            {[0, 1, 2].map((i) => (
              <div key={i} className="card flex h-36 gap-5 p-4">
                <span className="flex-1 space-y-3 pt-2">
                  <span className="block h-4 w-2/3 rounded-full bg-slate-100" />
                  <span className="block h-4 w-1/3 rounded-full bg-slate-100" />
                </span>
                <span className="h-full w-28 rounded-lg bg-slate-100" />
              </div>
            ))}
          </div>
        ) : open.length === 0 ? (
          <p className="card px-5 py-10 text-center text-slate-600">{t.open.empty}</p>
        ) : (
          <DeadlineTimeline list={open.slice(0, SHOWN)} reveal />
        )}
      </div>
      <div className="mt-8 text-center">
        <Link to="/app" className="btn-primary">
          {open && open.length > SHOWN ? t.open.all(open.length) : t.open.browse}
        </Link>
      </div>
    </section>
  );
}
