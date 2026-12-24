import { Link } from 'react-router-dom';
import { ClipboardCheck, PenLine, Search, Sparkles } from 'lucide-react';
import { AiQuota, useAiInfo } from '../AiTools';
import { useAuth } from '../AuthContext';
import { useData } from '../DataContext';
import { LinkPanel, LinkRow } from '../panels';
import { useAppText } from '../text';
import { DeadlineChip, ProgramBadge, Spinner } from '../ui';
import { daysUntil } from '../util';

type AiStatus = 'locked' | 'checking' | 'active' | 'soon';

/**
 * The AI's state for the signed-in user: still checking, active or not set up yet.
 * Every regular account has 10 free uses per day; 'locked'
 * is left for when today's uses have run out.
 */
export function useAiStatus(): AiStatus {
  const { profile } = useAuth();
  const info = useAiInfo(!!profile);
  if (!info) return 'checking';
  if (!info.configured) return 'soon';
  return info.remaining === 0 ? 'locked' : 'active';
}

/**
 * /app/ai — the AI assistant's home: what it does, whether it's on, and a quick
 * way into the letter or review tool for each tracked opportunity. The tools
 * themselves live on the opportunity page (/o/:id?tab=letter|review).
 */
export default function AiPage() {
  const { tx, lang } = useAppText();
  const h = tx.aiHub;
  const { profile } = useAuth();
  const { opportunities, saved } = useData();
  const status = useAiStatus();
  const info = useAiInfo(!!profile);


  if (!opportunities || !profile) return <Spinner label={tx.loading} />;

  const tracked = opportunities
    .filter((o) => {
      const item = saved.get(o.id);
      return item && (item.status === 'saved' || item.status === 'applied') && daysUntil(o.deadline) >= 0;
    })
    .sort((a, b) => a.deadline.localeCompare(b.deadline));
  const aboutLength = profile.about?.trim().length ?? 0;

  return (
    <div className="space-y-6">
      <header>
        <h1 className="page-title">{h.title}</h1>
        <p className="mt-1 max-w-2xl text-slate-600">{h.sub}</p>
        {status === 'soon' && <p className="mt-4 rounded-lg bg-amber-100 px-4 py-3 text-amber-950">{tx.ai.comingSoon}</p>}
      </header>

      <AiQuota info={info} />

      <div className="grid items-start gap-4 lg:grid-cols-3">
        <section className="min-w-0 card p-5 sm:p-6 lg:col-span-2" aria-labelledby="ai-pick">
          <h2 id="ai-pick" className="text-xl font-bold">
            {h.pickTitle}
          </h2>
          <p className="mt-1 text-sm text-slate-500">{h.pickSub}</p>
          {tracked.length === 0 ? (
            <div className="mt-4 flex flex-col items-start gap-3 rounded-2xl bg-paper p-4">
              <p className="text-sm text-slate-600">{h.pickEmpty}</p>
              <Link to="/app" className="btn-secondary py-2! text-sm">
                <Search className="h-4 w-4" aria-hidden="true" />
                {h.pickFind}
              </Link>
            </div>
          ) : (
            <ul className="mt-4 divide-y divide-line/70">
              {tracked.map((o) => (
                <li key={o.id} className="flex flex-col gap-3 py-3 first:pt-0 last:pb-0 sm:flex-row sm:items-center">
                  <div className="flex min-w-0 flex-1 items-center gap-3">
                    <ProgramBadge program={o.program} />
                    <div className="min-w-0">
                      <Link to={`/o/${o.id}`} className="block truncate font-bold text-ink hover:text-brand-700">
                        {o.title}
                      </Link>
                      <div className="mt-1 flex flex-wrap items-center gap-2">
                        <span className="truncate text-sm text-slate-500">{o.program}</span>
                        <DeadlineChip deadline={o.deadline} />
                      </div>
                    </div>
                  </div>
                  {status !== 'soon' && <div className="flex shrink-0 gap-2">
                    <Link
                      to={`/o/${o.id}?tab=letter`}
                      className="btn-primary px-3.5!"
                    >
                      <PenLine className="h-4 w-4" aria-hidden="true" />
                      {h.write}
                    </Link>
                    <Link
                      to={`/o/${o.id}?tab=review`}
                      className="btn-secondary px-3.5!"
                    >
                      <ClipboardCheck className="h-4 w-4" aria-hidden="true" />
                      {h.review}
                    </Link>
                  </div>}
                </li>
              ))}
            </ul>
          )}
        </section>

        <div className="space-y-4">
          <section className="card p-5 sm:p-6">
            <h2 className="font-bold">{h.aboutTitle}</h2>
            <p className="mt-1.5 text-[0.9375rem] text-slate-600">{aboutLength ? h.aboutFilled(aboutLength) : h.aboutEmpty}</p>
            <Link to="/app/profile" className="mt-3 inline-block font-semibold text-brand-700 underline-offset-4 hover:underline">
              {h.aboutCta}
            </Link>
          </section>

          <section className="card p-5 sm:p-6">
            <h2 className="font-bold">{h.howTitle}</h2>
            <ol className="mt-3 space-y-3">
              {h.how.map((step, i) => (
                <li key={step.title} className="flex gap-3">
                  <span className="flex h-7 w-7 shrink-0 items-center justify-center rounded-md bg-brand-50 text-sm font-bold text-brand-800">{i + 1}</span>
                  <span className="min-w-0">
                    <span className="block font-semibold text-ink">{step.title}</span>
                    <span className="block text-[0.9375rem] text-slate-600">{step.text}</span>
                  </span>
                </li>
              ))}
            </ol>
          </section>
        </div>
      </div>

      <LinkPanel>
        <LinkRow to="/app/chat" Icon={Sparkles} title={lang === 'az' ? 'AI çatdan soruş' : 'Ask the AI chat'} sub={lang === 'az' ? 'Fürsətlər, müraciət və viza barədə' : 'About opportunities, applications and visas'} />
      </LinkPanel>
    </div>
  );
}
