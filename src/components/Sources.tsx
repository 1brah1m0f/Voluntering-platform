import { useLang } from '../i18n';
import { PROGRAMS } from '../lib/programs';

/** Where the opportunities come from: a still row of logos linking to the official sites. */
export default function Sources() {
  const { t } = useLang();
  return (
    <section aria-labelledby="sources-title" className="border-t border-line">
      <div className="container-x py-10">
        <h2 id="sources-title" className="text-base font-semibold text-slate-600!">
          {t.sources}
        </h2>
        <ul className="mt-5 flex flex-wrap items-center gap-x-8 gap-y-5">
          {PROGRAMS.filter((p) => p.src).map((p) => (
            <li key={p.name}>
              <a href={p.href} target="_blank" rel="noopener noreferrer" className="logo-inset flex h-12 items-center rounded-md">
                <img src={p.src} alt={p.name} loading="lazy" className="max-h-10 w-auto max-w-32 object-contain" />
              </a>
            </li>
          ))}
        </ul>
      </div>
    </section>
  );
}
