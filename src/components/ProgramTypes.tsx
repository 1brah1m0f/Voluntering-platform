import { Link } from 'react-router-dom';
import type { Kind } from '../app/types';
import { useLang } from '../i18n';
import { hueStyle, KIND_LOOK } from '../lib/kinds';

// Same order as t.types.items: the matching guide or programme page, and the kind's look.
const TARGETS: { to: string; kind: Kind }[] = [
  { to: '/guides/youth-exchange', kind: 'youth_exchange' },
  { to: '/programs/salto-youth', kind: 'training' },
  { to: '/programs/european-solidarity-corps', kind: 'volunteering' },
  { to: '/programs/un-volunteers', kind: 'online' },
];

/** The kinds of programme as cards that stack while scrolling, each keeping its title edge visible. */
export default function ProgramTypes() {
  const { t } = useLang();
  const p = t.types;
  return (
    <section aria-labelledby="types-title" className="container-x max-w-4xl! py-14 sm:py-20">
      <h2 id="types-title" className="section-title">
        {p.title}
      </h2>
      <p className="mt-2 max-w-2xl text-lg text-slate-600">{p.subtitle}</p>
      <div className="mt-8 space-y-4">
        {p.items.map((item, i) => {
          const { to, kind } = TARGETS[i];
          const { color, Icon } = KIND_LOOK[kind];
          return (
            <article
              key={item.title}
              style={{ ...hueStyle(color), top: `calc(5.5rem + ${i * 1.25}rem)` }}
              className="tint sticky rounded-3xl p-6 shadow-[0_-10px_30px_-18px_rgb(26_26_26/0.25)] motion-reduce:static sm:p-9 lg:min-h-80"
            >
              <div className="grid h-full gap-6 sm:grid-cols-[1fr_15rem] sm:gap-10">
                <div className="flex flex-col items-start">
                  <Icon className="hue h-9 w-9" aria-hidden="true" />
                  <h3 className="mt-4 text-2xl font-bold tracking-[-0.02em] sm:text-3xl">{item.title}</h3>
                  <p className="mt-2 text-slate-700 sm:text-lg sm:leading-relaxed">{item.text}</p>
                  <Link to={to} className="hue mt-5 font-semibold underline underline-offset-4">
                    {item.link}
                  </Link>
                </div>
                <dl className="grid grid-cols-3 gap-3 self-end sm:grid-cols-1 sm:gap-4">
                  {(['length', 'age', 'costs'] as const).map((k) => (
                    <div key={k}>
                      <dt className="text-sm text-slate-600">{p.labels[k]}</dt>
                      <dd className="font-semibold leading-snug text-ink sm:text-xl">{item[k]}</dd>
                    </div>
                  ))}
                </dl>
              </div>
            </article>
          );
        })}
      </div>
      <p className="mt-6 max-w-2xl text-slate-600">{p.note}</p>
    </section>
  );
}
