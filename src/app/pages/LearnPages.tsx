import { ProgramQuestions } from '../ProgramQuestions';
import { useState } from 'react';
import { Link, useParams } from 'react-router-dom';
import { ArrowLeft, ExternalLink } from 'lucide-react';
import { GUIDES, guideBySlug, type Platform } from '../../content/guides';
import { InstallLink, detectPlatform } from '../../components/InstallPrompt';
import { localProgram } from '../../content/local';
import { PROGRAM_PAGES, programPageBySlug } from '../../content/programs';
import { useData } from '../DataContext';
import { OpportunityRow, RowList } from '../OpportunityRow';
import { useAppText } from '../text';
import { ErrorState, ProgramBadge, SaveButton, Spinner } from '../ui';
import { daysUntil } from '../util';
import { LocalProgramPage } from './LocalPage';

export function BackLink({ to, label }: { to: string; label: string }) {
  return (
    <Link to={to} className="min-h-10 inline-flex items-center gap-1.5 text-sm font-semibold text-slate-600 hover:text-brand-700">
      <ArrowLeft className="h-4 w-4" aria-hidden="true" />
      {label}
    </Link>
  );
}

/** /guides: the guides in reading order, then the programmes. */
export function GuidesPage() {
  const { tx, lang } = useAppText();
  const { opportunities } = useData();
  const openIn = (name: string) => (opportunities ?? []).filter((o) => o.published && o.program === name && daysUntil(o.deadline) >= 0).length;
  // The numbered path is about applying; installing the app is linked under it instead.
  const path = GUIDES.filter((g) => g.slug !== 'install-app');
  const installGuide = guideBySlug('install-app');

  const linkClass = 'text-lg font-semibold text-ink after:absolute after:inset-0 group-hover:text-brand-700';
  return (
    <div>
      <h1 className="page-title">{tx.learn.title}</h1>
      <p className="mt-1 max-w-2xl text-slate-600">{tx.learn.sub}</p>

      <h2 className="mt-8 text-xl font-bold">{tx.learn.guidesTitle}</h2>
      <ol className="mt-3 divide-y divide-line overflow-hidden card">
        {path.map((g, i) => (
          <li key={g.slug} className="group relative flex gap-4 px-4 py-4 transition-colors hover:bg-slate-50 sm:gap-5 sm:px-5 sm:py-5">
            <span className="flex h-10 w-10 shrink-0 items-center justify-center rounded-lg bg-brand-50 text-lg font-bold text-brand-800" aria-hidden="true">
              {i + 1}
            </span>
            <div className="min-w-0">
              <h3>
                <Link to={`/guides/${g.slug}`} className={linkClass}>
                  {g.text[lang].title}
                </Link>
              </h3>
              <p className="mt-0.5 text-slate-700">{g.text[lang].summary}</p>
              <p className="mt-1 text-sm text-slate-600">{tx.learn.minutes(g.minutes)}</p>
            </div>
          </li>
        ))}
      </ol>

      <h2 className="mt-10 text-xl font-bold">{tx.learn.programsTitle}</h2>
      <ul className="mt-3 divide-y divide-line overflow-hidden card">
        {PROGRAM_PAGES.map((p) => (
          <li key={p.slug} className="group relative flex items-center gap-4 px-4 py-4 transition-colors hover:bg-slate-50 sm:gap-5 sm:px-5">
            <ProgramBadge program={p.name} />
            <div className="min-w-0 flex-1">
              <h3>
                <Link to={`/programs/${p.slug}`} className={linkClass}>
                  {p.name}
                </Link>
              </h3>
              <p className="text-slate-700">{p.text[lang].tagline}</p>
              <p className="mt-1 text-sm text-slate-600">{tx.program.open(openIn(p.name))}</p>
            </div>
          </li>
        ))}
      </ul>
      <Link to="/programs" className="mt-4 flex min-h-11 w-fit items-center font-semibold text-brand-700 underline-offset-4 hover:underline">
        {tx.local.title}
      </Link>
      {installGuide && (
        <Link to={`/guides/${installGuide.slug}`} className="inline-flex min-h-11 items-center font-semibold text-brand-700 underline-offset-4 hover:underline">
          {installGuide.text[lang].title}
        </Link>
      )}
    </div>
  );
}

/** /guides/:slug — one guide. */
export function GuidePage() {
  const { slug = '' } = useParams();
  const { tx, lang } = useAppText();
  const guide = guideBySlug(slug);
  const [platform, setPlatform] = useState<Platform>(detectPlatform);

  if (!guide) {
    return (
      <div>
        <BackLink to="/guides" label={tx.learn.allGuides} />
        <p className="mt-10 rounded-3xl border border-dashed border-slate-300 py-14 text-center text-slate-500">{tx.detail.notFound}</p>
      </div>
    );
  }
  const g = guide.text[lang];
  const others = GUIDES.filter((x) => x.slug !== guide.slug).slice(0, 3);
  // A guide for one kind of opportunity links to that kind; general ones to the whole list.
  const browse = guide.kinds.length === 1 ? `/app?kind=${guide.kinds[0]}` : '/app';

  return (
    <div className="mx-auto max-w-[44rem]">
      <BackLink to="/guides" label={tx.learn.allGuides} />
      <article className="mt-4">
        <p className="text-slate-600">
          {tx.learn.minutes(guide.minutes)}
        </p>
        <h1 className="page-title mt-1">{g.title}</h1>
        <p className="mt-3 text-lg leading-8 text-slate-600">{g.summary}</p>
        {/* Device picker: sections tied to a platform show one at a time. */}
        {g.sections.some((sec) => sec.platform) && (
          <div role="tablist" className="mt-6 grid grid-cols-2 gap-2 sm:grid-cols-4">
            {g.sections.map(
              (sec) =>
                sec.platform && (
                  <button
                    key={sec.platform}
                    type="button"
                    role="tab"
                    aria-selected={platform === sec.platform}
                    onClick={() => setPlatform(sec.platform!)}
                    className={`rounded-2xl border px-3 py-2.5 text-sm font-bold transition ${
                      platform === sec.platform ? 'border-brand-700 bg-brand-700 text-white' : 'border-line bg-white text-slate-700 hover:border-brand-300'
                    }`}
                  >
                    {sec.h}
                  </button>
                ),
            )}
          </div>
        )}
        <div className="mt-8 space-y-8">
          {g.sections.filter((sec) => !sec.platform || sec.platform === platform).map((sec) => (
            <section key={sec.h}>
              <h2 className="text-xl font-bold">{sec.h}</h2>
              {sec.p.map((para) => (
                <p key={para.slice(0, 40)} className="mt-3 text-[1.0625rem] leading-[1.7] text-slate-800">
                  {para}
                </p>
              ))}
              {sec.install && (
                <div className="mt-5">
                  <InstallLink hint={sec.installHint} />
                </div>
              )}
              {sec.images && (
                <div className="mt-5 grid grid-cols-2 gap-3 sm:grid-cols-3">
                  {sec.images.map((img) => (
                    <figure key={img.src}>
                      <img src={img.src} alt={img.alt} loading="lazy" width={739} height={900} className="h-auto w-full rounded-2xl border border-line" />
                      <figcaption className="mt-1.5 text-xs leading-snug text-slate-500">{img.alt}</figcaption>
                    </figure>
                  ))}
                </div>
              )}
            </section>
          ))}
        </div>
        <div className="mt-10 border-t border-line pt-6">
          <p className="flex items-center gap-2 text-sm font-bold text-slate-900">
            {tx.learn.sources}
          </p>
          <ul className="mt-2 space-y-1.5">
            {guide.links.map((l) => (
              <li key={l.href}>
                <a href={l.href} target="_blank" rel="noopener noreferrer" className="inline-flex items-center gap-1.5 text-sm font-semibold text-brand-700 hover:underline">
                  {l.label}
                  <ExternalLink className="h-3.5 w-3.5" aria-hidden="true" />
                </a>
              </li>
            ))}
          </ul>
        </div>
        <Link to={browse} className="btn-primary mt-8">
          {tx.learn.browse}
        </Link>
      </article>

      <h2 className="mt-10 text-lg font-extrabold">{tx.learn.related}</h2>
      <ul className="mt-2">
        {others.map((o) => (
          <li key={o.slug}>
            <Link to={`/guides/${o.slug}`} className="inline-flex min-h-11 items-center font-medium text-brand-700 underline-offset-4 hover:underline">
              {o.text[lang].title}
            </Link>
          </li>
        ))}
      </ul>
    </div>
  );
}

/** /programs/:slug — what the programme is, plus its open opportunities. */
export function ProgramPage() {
  const { slug = '' } = useParams();
  const { tx, lang } = useAppText();
  const { opportunities, error, reload } = useData();
  const page = programPageBySlug(slug);
  const local = localProgram(slug);

  if (local) return <LocalProgramPage p={local} />;
  if (!page) {
    return (
      <div>
        <BackLink to="/guides" label={tx.learn.title} />
        <p className="mt-10 rounded-3xl border border-dashed border-slate-300 py-14 text-center text-slate-500">{tx.detail.notFound}</p>
      </div>
    );
  }
  if (error) return <ErrorState onRetry={reload} />;
  if (!opportunities) return <Spinner label={tx.loading} />;

  const t = page.text[lang];
  const open = opportunities.filter((o) => o.published && o.program === page.name && daysUntil(o.deadline) >= 0);
  return (
    <div>
      <BackLink to="/guides" label={tx.learn.title} />
      <header className="mt-4 flex flex-wrap items-center gap-x-5 gap-y-4 sm:flex-nowrap">
        <ProgramBadge program={page.name} size="lg" />
        <div className="w-full min-w-0 sm:w-auto sm:flex-1">
          <h1 className="page-title">{page.name}</h1>
          <p className="mt-0.5 text-slate-600">{t.tagline}</p>
        </div>
        <a href={page.href} target="_blank" rel="noopener noreferrer" className="btn-secondary">
          {tx.program.official}
          <ExternalLink className="h-4 w-4" aria-hidden="true" />
        </a>
      </header>

      <p className="mt-6 max-w-[68ch] text-[1.0625rem] leading-[1.7] text-slate-800">{t.about}</p>
      <dl className="mt-5 divide-y divide-line card px-4 sm:px-5">
        {[
          [tx.program.who, t.who],
          [tx.program.costs, t.costs],
        ].map(([label, value]) => (
          <div key={label} className="grid gap-x-3 py-3 sm:grid-cols-[9rem_1fr]">
            <dt className="text-slate-600">{label}</dt>
            <dd className="text-ink">{value}</dd>
          </div>
        ))}
      </dl>

      <h2 className="mt-10 text-xl font-extrabold tracking-tight">{tx.program.open(open.length)}</h2>
      {open.length === 0 ? (
        <p className="mt-4 rounded-3xl border border-dashed border-slate-300 px-6 py-10 text-center text-slate-500">{tx.program.none}</p>
      ) : (
        <div className="mt-3">
          <RowList>
            {open.map((o) => (
              <OpportunityRow key={o.id} o={o} action={<SaveButton id={o.id} withLabel />} />
            ))}
          </RowList>
        </div>
      )}
      <ProgramQuestions key={page.slug} scope={`program:${page.slug}`} />
    </div>
  );
}
