import { Link } from 'react-router-dom';
import { useLang } from '../i18n';

export default function HowItWorks() {
  const { t } = useLang();
  return (
    <section id="how" aria-labelledby="how-title" className="bg-paper">
      <div className="container-x grid gap-10 py-16 sm:py-20 lg:grid-cols-[1fr_1.6fr] lg:gap-16">
        <div>
          <h2 id="how-title" className="section-title">
            {t.how.title}
          </h2>
          <p className="mt-3 text-lg text-slate-600">{t.how.subtitle}</p>
          <Link to="/register" className="btn-primary mt-6">
            {t.how.cta}
          </Link>
        </div>
        <ol className="space-y-8">
          {t.how.steps.map((step, i) => (
            <li key={step.title} className="flex gap-5">
              <span className="flex h-10 w-10 shrink-0 items-center justify-center rounded-lg bg-brand-700 text-lg font-bold text-white" aria-hidden="true">
                {i + 1}
              </span>
              <div>
                <h3 className="text-lg font-bold leading-10">{step.title}</h3>
                <p className="max-w-xl text-slate-700">{step.text}</p>
              </div>
            </li>
          ))}
        </ol>
      </div>
    </section>
  );
}
