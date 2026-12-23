import { useState, type FormEvent } from 'react';
import { Search } from 'lucide-react';
import { Link, useNavigate } from 'react-router-dom';
import type { Kind } from '../app/types';
import { useLang } from '../i18n';
import { hueStyle, KIND_LOOK } from '../lib/kinds';

// Same order as t.hero.quick.
const QUICK: Kind[] = ['youth_exchange', 'training', 'volunteering', 'online'];

/** What the site does, and the search itself. The words come up one after another, once. */
export default function Hero() {
  const { t, lang } = useLang();
  const navigate = useNavigate();
  const [q, setQ] = useState('');
  const submit = (e: FormEvent) => {
    e.preventDefault();
    navigate(q.trim() ? `/app?q=${encodeURIComponent(q.trim())}` : '/app');
  };
  const words = t.hero.title.split(' ');
  return (
    <section className="pb-10 text-center sm:pb-12">
      <div className="band">
        <div className="container-x pb-20 pt-12 sm:pb-24 sm:pt-20">
          <h1
            key={lang}
            aria-label={t.hero.title}
            className="mx-auto max-w-4xl text-balance text-[2.5rem] font-bold leading-[1.08] text-[#fff] tracking-[-0.035em] sm:text-[4.5rem]"
          >
            {words.map((w, i) => (
              <span key={i} aria-hidden="true">
                <span className="-mb-[0.18em] inline-block overflow-hidden pb-[0.18em] align-bottom">
                  <span className="inline-block" style={{ animation: `word-up 0.7s var(--ease-openly) ${i * 55}ms both` }}>
                    {w}
                  </span>
                </span>{' '}
              </span>
            ))}
          </h1>
          <p className="mx-auto mt-5 max-w-xl text-lg leading-relaxed text-[#fff]/90 sm:text-xl" style={{ animation: `rise 0.6s var(--ease-openly) ${words.length * 55}ms both` }}>
            {t.hero.subtitle}
          </p>
        </div>
      </div>
      {/* The search sits on the edge of the band. */}
      <div className="container-x -mt-9" style={{ animation: `rise 0.6s var(--ease-openly) ${words.length * 55 + 80}ms both` }}>
        <form onSubmit={submit} role="search" className="mx-auto flex max-w-2xl items-center gap-2 rounded-full border-4 border-sun bg-white p-1 pl-5 shadow-soft">
          <Search className="h-5 w-5 shrink-0 text-slate-500" aria-hidden="true" />
          <input
            type="search"
            value={q}
            onChange={(e) => setQ(e.target.value)}
            placeholder={t.hero.searchPh}
            aria-label={t.hero.searchLabel}
            className="h-12 min-w-0 flex-1 bg-transparent text-base text-ink placeholder:text-slate-500 focus-visible:ring-0!"
          />
          <button type="submit" className="btn-primary h-12 px-6!">
            {t.hero.searchBtn}
          </button>
        </form>
        <ul className="mt-6 flex flex-wrap justify-center gap-2">
          {t.hero.quick.map((label, i) => {
            const { color, Icon } = KIND_LOOK[QUICK[i]];
            return (
              <li key={label}>
                <Link
                  to={`/app?kind=${QUICK[i]}`}
                  style={hueStyle(color)}
                  className="inline-flex min-h-11 items-center gap-2 rounded-full bg-white px-4 font-medium text-ink shadow-card transition duration-150 ease-openly hover:shadow-lift active:scale-[0.97]"
                >
                  <Icon className="hue h-5 w-5" aria-hidden="true" />
                  {label}
                </Link>
              </li>
            );
          })}
        </ul>
      </div>
    </section>
  );
}
