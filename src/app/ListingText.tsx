import { Check } from 'lucide-react';
import { REQUIREMENTS, type Details, type Part } from './details';
import { useAppText } from './text';

/** The text of a listing: what it is, then the minimum requirements in a card, then its other lists. */
export function ListingText({ details: { intro, parts, note } }: { details: Details }) {
  const { tx } = useAppText();
  // The lists come in Azerbaijani; their headings follow the language of the page.
  const heading = (p: Part) => (tx.listing as Record<string, string>)[p.title] ?? p.title;
  return (
    <>
      {intro && <p className="mt-6 max-w-[68ch] whitespace-pre-line text-[1.0625rem] leading-[1.7] text-slate-800">{intro}</p>}
      {parts.map((p) =>
        p.title === REQUIREMENTS ? (
          <section key={p.title} className="card mt-6 p-4 sm:p-5">
            <h2 className="text-lg font-bold">{heading(p)}</h2>
            <ul className="mt-3 space-y-2.5">
              {p.items.map((item) => (
                <li key={item} className="flex gap-3 text-[1.0625rem] leading-snug text-ink">
                  <span className="mt-px flex h-6 w-6 shrink-0 items-center justify-center rounded-full bg-emerald-100 text-emerald-800">
                    <Check className="h-4 w-4" aria-hidden="true" />
                  </span>
                  {item}
                </li>
              ))}
            </ul>
          </section>
        ) : (
          <section key={p.title} className="mt-7 max-w-[68ch]">
            <h2 className="text-lg font-bold">{heading(p)}</h2>
            {p.numbered ? (
              <ol className="mt-2.5 space-y-2.5">
                {p.items.map((item, i) => (
                  <li key={item} className="flex gap-3 text-[1.0625rem] leading-snug text-slate-800">
                    <span className="flex h-6 w-6 shrink-0 items-center justify-center rounded-full bg-brand-50 text-sm font-bold text-brand-800" aria-hidden="true">
                      {i + 1}
                    </span>
                    {item}
                  </li>
                ))}
              </ol>
            ) : (
              <ul className="mt-2.5 list-disc space-y-1.5 pl-6 text-[1.0625rem] leading-snug text-slate-800 marker:text-slate-400">
                {p.items.map((item) => (
                  <li key={item}>{item}</li>
                ))}
              </ul>
            )}
          </section>
        ),
      )}
      {note && <p className="mt-6 max-w-[68ch] whitespace-pre-line text-sm text-slate-600">{note}</p>}
    </>
  );
}
