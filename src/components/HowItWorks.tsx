import { useRef } from 'react';
import { BellRing, ListChecks, Send } from 'lucide-react';
import { Link } from 'react-router-dom';
import { useLang } from '../i18n';
import { Rise, prefersReducedMotion, useScrollThrough } from '../lib/motion';

const ICONS = [BellRing, ListChecks, Send];

/** One sentence that fills in, word by word, as it is scrolled through. */
function Statement({ text }: { text: string }) {
  const ref = useRef<HTMLParagraphElement>(null);
  const still = prefersReducedMotion();
  const words = text.split(' ');
  useScrollThrough(
    ref,
    (p) => {
      // From the bottom of the screen (0) to its middle (about 0.55).
      const lit = Math.round((Math.max(0, p - 0.12) / 0.5) * words.length);
      ref.current?.querySelectorAll<HTMLElement>('span').forEach((el, i) => {
        el.style.opacity = i < lit ? '1' : '0.18';
      });
    },
    !still,
  );
  return (
    <p ref={ref} className="text-balance text-[1.875rem] font-bold leading-[1.2] tracking-[-0.025em] text-ink sm:text-5xl sm:leading-[1.15]">
      {words.map((w, i) => (
        <span key={i} className="transition-opacity duration-300">
          {w}{' '}
        </span>
      ))}
    </p>
  );
}

export default function HowItWorks() {
  const { t } = useLang();
  return (
    <section id="how" aria-label={t.how.title} className="container-x max-w-4xl! py-16 sm:py-28">
      <Statement text={t.how.statement} />
      <ol className="mt-12 grid gap-3 sm:mt-16 sm:grid-cols-3">
        {t.how.steps.map((step, i) => {
          const Icon = ICONS[i];
          return (
            <Rise as="li" key={step.title} delay={i * 80} className="card p-5">
              <Icon className="h-7 w-7 text-brand-600" aria-hidden="true" />
              <h3 className="mt-4 text-lg font-bold">{step.title}</h3>
              <p className="mt-1.5 text-slate-600">{step.text}</p>
            </Rise>
          );
        })}
      </ol>
      <div className="mt-8 flex flex-wrap items-center gap-x-5 gap-y-3">
        <Link to="/register" className="btn-primary">
          {t.how.cta}
        </Link>
        <p className="text-slate-600">{t.how.subtitle}</p>
      </div>
    </section>
  );
}
