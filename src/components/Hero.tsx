import { useState, type FormEvent } from 'react';
import { Search } from 'lucide-react';
import { Link, useNavigate } from 'react-router-dom';
import { useLang } from '../i18n';

/** What the site does and the search itself. No illustration: the list right below is the proof. */
export default function Hero() {
  const { t } = useLang();
  const navigate = useNavigate();
  const [q, setQ] = useState('');
  const submit = (e: FormEvent) => {
    e.preventDefault();
    navigate(q.trim() ? `/app?q=${encodeURIComponent(q.trim())}` : '/app');
  };
  return (
    <section className="bg-brand-800 text-white">
      <div className="container-x pb-24 pt-12 sm:pb-28 sm:pt-20">
        <h1 className="max-w-3xl text-balance text-[2.125rem] font-bold leading-[1.12] tracking-[-0.02em] text-white! sm:text-[3.25rem]">{t.hero.title}</h1>
        <p className="mt-4 max-w-2xl text-lg leading-relaxed text-brand-50 sm:text-xl">{t.hero.subtitle}</p>
        <form onSubmit={submit} role="search" className="mt-8 flex max-w-2xl flex-col gap-2 sm:flex-row">
          <label className="relative flex-1">
            <span className="sr-only">{t.hero.searchLabel}</span>
            <Search className="pointer-events-none absolute left-4 top-1/2 h-5 w-5 -translate-y-1/2 text-[#55656e]" aria-hidden="true" />
            <input
              type="search"
              value={q}
              onChange={(e) => setQ(e.target.value)}
              placeholder={t.hero.searchPh}
              className="h-14 w-full rounded-lg border-0 bg-[#fff] pl-12 pr-4 text-base text-[#14252b] placeholder:text-[#55656e] focus-visible:ring-sun focus-visible:ring-offset-brand-800"
            />
          </label>
          <button type="submit" className="h-14 rounded-lg bg-sun px-8 font-semibold text-[#14252b] transition-colors hover:bg-[#ffd566] focus-visible:ring-white focus-visible:ring-offset-brand-800">
            {t.hero.searchBtn}
          </button>
        </form>
        <ul className="mt-5 flex flex-wrap gap-x-6 gap-y-2">
          {t.hero.quick.map((x) => (
            <li key={x.to}>
              <Link to={x.to} className="inline-block py-1 font-medium text-white underline decoration-brand-400 decoration-2 underline-offset-4 transition-colors hover:decoration-sun focus-visible:ring-sun focus-visible:ring-offset-brand-800">
                {x.label}
              </Link>
            </li>
          ))}
        </ul>
      </div>
    </section>
  );
}
