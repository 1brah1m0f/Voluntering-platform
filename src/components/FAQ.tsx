import { ChevronDown } from 'lucide-react';
import { useLang } from '../i18n';

export default function FAQ() {
  const { t } = useLang();
  return (
    <section id="faq" aria-labelledby="faq-title" className="container-x grid gap-6 py-16 sm:py-20 lg:grid-cols-[1fr_1.6fr] lg:gap-16">
      <h2 id="faq-title" className="section-title">
        {t.faq.title}
      </h2>
      <div className="divide-y divide-line border-y border-line">
        {t.faq.items.map((item) => (
          <details key={item.q} className="group">
            <summary className="flex cursor-pointer list-none items-center justify-between gap-4 py-4 text-left text-[1.0625rem] font-semibold text-ink hover:text-brand-700 [&::-webkit-details-marker]:hidden">
              {item.q}
              <ChevronDown className="h-5 w-5 shrink-0 text-slate-500 transition-transform group-open:rotate-180" aria-hidden="true" />
            </summary>
            <p className="max-w-2xl pb-5 text-slate-700">{item.a}</p>
          </details>
        ))}
      </div>
    </section>
  );
}
