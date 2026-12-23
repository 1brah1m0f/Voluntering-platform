import { Link } from 'react-router-dom';
import { useLang } from '../i18n';

// Same order as t.types.items: the matching guide or programme page.
const TARGETS = ['/guides/youth-exchange', '/programs/salto-youth', '/programs/european-solidarity-corps', '/programs/un-volunteers'];

/** The kinds of programme side by side, so length, age and costs can be compared line by line. */
export default function ProgramTypes() {
  const { t } = useLang();
  const p = t.types;
  return (
    <section aria-labelledby="types-title" className="container-x py-16 sm:py-24">
      <h2 id="types-title" className="section-title">
        {p.title}
      </h2>
      <p className="mt-3 max-w-2xl text-lg text-slate-600">{p.subtitle}</p>
      <div className="mt-8 grid gap-x-8 sm:grid-cols-2 lg:grid-cols-4">
        {p.items.map((item, i) => (
          <article key={item.title} className="flex flex-col border-t-2 border-brand-700 py-5">
            <h3 className="text-lg font-bold">{item.title}</h3>
            <p className="mt-1.5 text-slate-700 sm:mt-2 lg:flex-1">{item.text}</p>
            <dl className="mt-3 grid grid-cols-3 gap-3 text-[0.9375rem] sm:mt-4 sm:block sm:divide-y sm:divide-line sm:border-y sm:border-line">
              {(['length', 'age', 'costs'] as const).map((k) => (
                <div key={k} className="sm:flex sm:justify-between sm:gap-3 sm:py-2">
                  <dt className="text-slate-600">{p.labels[k]}</dt>
                  <dd className="font-semibold leading-snug sm:text-right text-ink">{item[k]}</dd>
                </div>
              ))}
            </dl>
            <Link to={TARGETS[i]} className="mt-3 self-start sm:mt-4 font-semibold text-brand-700 underline underline-offset-4 hover:text-brand-900">
              {item.link}
            </Link>
          </article>
        ))}
      </div>
      <p className="mt-6 max-w-2xl text-slate-600">{p.note}</p>
    </section>
  );
}
