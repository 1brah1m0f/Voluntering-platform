import { Link } from 'react-router-dom';
import { INTERESTS, INTEREST_IDS } from '../app/taxonomy';
import type { Opportunity } from '../app/types';
import { useLang } from '../i18n';
import { hueStyle, TOPIC_LOOK } from '../lib/kinds';
import { Rise } from '../lib/motion';

/** Topics with how many opportunities each has open now. Empty ones are left out. */
export default function Topics({ open }: { open: Opportunity[] | null }) {
  const { t, lang } = useLang();
  const topics = INTEREST_IDS.map((id) => ({ id, n: (open ?? []).filter((o) => o.interests.includes(id)).length }))
    .filter((x) => x.n > 0)
    .sort((a, b) => b.n - a.n);
  if (topics.length < 3) return null;
  return (
    <section aria-labelledby="topics-title" className="container-x max-w-4xl! py-10 sm:py-14">
      <h2 id="topics-title" className="section-title">
        {t.topics.title}
      </h2>
      <ul className="mt-6 grid grid-cols-2 gap-3 sm:grid-cols-3">
        {topics.map(({ id, n }, i) => {
          const { color, Icon } = TOPIC_LOOK[id];
          return (
            <Rise as="li" key={id} delay={(i % 3) * 50}>
              <Link to={`/app?topic=${id}`} style={hueStyle(color)} className="card flex h-full flex-col gap-3 p-4 transition-shadow duration-200 ease-openly hover:shadow-lift sm:flex-row sm:items-center">
                <span className="tint flex h-11 w-11 shrink-0 items-center justify-center rounded-lg">
                  <Icon className="hue h-6 w-6" aria-hidden="true" />
                </span>
                <span>
                  <span className="block font-semibold leading-snug text-ink">{INTERESTS[id][lang]}</span>
                  <span className="block text-sm text-slate-600">{t.journey.count(n)}</span>
                </span>
              </Link>
            </Rise>
          );
        })}
      </ul>
    </section>
  );
}
