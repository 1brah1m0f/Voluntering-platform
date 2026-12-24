import { Link } from 'react-router-dom';
import { ageText, statedAges } from '../app/details';
import { HOME } from '../app/filters';
import { DeadlineChip, ProgramLogo } from '../app/ui';
import type { Opportunity } from '../app/types';
import { useLang } from '../i18n';
import { Rise } from '../lib/motion';
import { programLogo } from '../lib/programs';

const SHOWN = 6;

/** Programmes in Azerbaijan that take volunteers now, by the badges people know them by. */
export default function LocalOpen({ open }: { open: Opportunity[] | null }) {
  const { t, lang } = useLang();
  const local = (open ?? []).filter((o) => o.country === HOME && o.kind === 'volunteering');
  if (local.length < 3) return null;
  // One programme of every badge first, so that four of the same do not fill the section.
  const badges = new Set<string>();
  const first = local.filter((o) => {
    const logo = programLogo(o.program);
    return logo && !badges.has(logo) && badges.add(logo);
  });
  const shown = [...new Set([...first, ...local])].slice(0, SHOWN);
  return (
    <section aria-labelledby="local-title" className="container-x max-w-4xl! py-10 sm:py-14">
      <h2 id="local-title" className="section-title">
        {t.local.title}
      </h2>
      <p className="mt-2 max-w-2xl text-lg text-slate-600">{t.local.subtitle}</p>
      <ul className="mt-6 grid grid-cols-2 gap-3 sm:grid-cols-3">
        {shown.map((o, i) => {
          const ages = statedAges(o.description);
          return (
            <Rise as="li" key={o.id} delay={(i % 3) * 50}>
              <Link to={`/o/${o.id}`} className="card flex h-full flex-col p-4 transition-shadow duration-200 ease-openly hover:shadow-lift">
                {programLogo(o.program) && <ProgramLogo program={o.program} className="mb-3 h-12! self-start" />}
                <span className="block font-semibold leading-snug text-ink">{o.program}</span>
                <span className="mt-1 block text-sm text-slate-600">{ages ? ageText(ages, lang) : o.city || o.country}</span>
                <span className="mt-auto pt-3">
                  <DeadlineChip deadline={o.deadline} />
                </span>
              </Link>
            </Rise>
          );
        })}
      </ul>
      <div className="mt-8 text-center">
        <Link to="/programs" className="btn-secondary">
          {t.local.all}
        </Link>
      </div>
    </section>
  );
}
