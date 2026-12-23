import { useEffect, useRef, useState, type ReactNode } from 'react';
import { useLocation } from 'react-router-dom';
import { useLang, type Lang } from '../i18n';
import { useTheme } from '../ThemeProvider';

/** A button that opens a small panel. Closes on Escape, an outside click and navigation. */
export function SiteMenu({ label, button, children, className = '' }: { label: string; button: ReactNode; children: ReactNode; className?: string }) {
  const [open, setOpen] = useState(false);
  const root = useRef<HTMLDivElement>(null);
  const trigger = useRef<HTMLButtonElement>(null);
  const location = useLocation();

  useEffect(() => setOpen(false), [location]);
  useEffect(() => {
    if (!open) return;
    const onDown = (e: PointerEvent) => {
      if (!root.current?.contains(e.target as Node)) setOpen(false);
    };
    const onKey = (e: KeyboardEvent) => {
      if (e.key !== 'Escape') return;
      setOpen(false);
      trigger.current?.focus();
    };
    document.addEventListener('pointerdown', onDown);
    document.addEventListener('keydown', onKey);
    return () => {
      document.removeEventListener('pointerdown', onDown);
      document.removeEventListener('keydown', onKey);
    };
  }, [open]);

  return (
    <div ref={root} className={`relative ${className}`}>
      <button
        ref={trigger}
        type="button"
        aria-label={label}
        aria-expanded={open}
        onClick={() => setOpen((v) => !v)}
        className="flex min-h-11 min-w-11 items-center justify-center gap-2 rounded-lg text-[#fff] transition-colors hover:bg-[#fff]/10"
      >
        {button}
      </button>
      {open && <div className="absolute right-0 top-full z-50 mt-2 w-72 max-w-[calc(100vw-2rem)] text-ink rounded-2xl border border-line bg-white p-2 shadow-soft">{children}</div>}
    </div>
  );
}

export const menuItemClass = 'flex min-h-11 w-full items-center gap-3 rounded-lg px-3 text-left text-[0.9375rem] font-medium text-slate-800 transition-colors hover:bg-slate-100';

/** Language and light/dark, in the same place for guests and members. */
export function DisplaySettings() {
  const { lang, setLang, t } = useLang();
  const { theme, toggleTheme } = useTheme();
  const row = 'flex items-center justify-between gap-3 px-3 py-1.5';
  const group = 'flex rounded-lg border border-line p-0.5';
  const item = (on: boolean) => `min-h-9 rounded-md px-3 text-sm font-semibold transition-colors ${on ? 'bg-brand-600 text-white' : 'text-slate-600 hover:text-brand-700'}`;
  return (
    <div className="border-t border-line pt-2">
      <div className={row}>
        <span className="text-sm text-slate-600">{t.nav.language}</span>
        <div role="group" aria-label={t.nav.language} className={group}>
          {(['az', 'en'] as Lang[]).map((l) => (
            <button key={l} type="button" aria-pressed={lang === l} onClick={() => setLang(l)} className={item(lang === l)}>
              {l === 'az' ? 'Az' : 'En'}
            </button>
          ))}
        </div>
      </div>
      <div className={row}>
        <span className="text-sm text-slate-600">{t.nav.theme}</span>
        <div role="group" aria-label={t.nav.theme} className={group}>
          {(['light', 'dark'] as const).map((k) => (
            <button key={k} type="button" aria-pressed={theme === k} onClick={() => theme !== k && toggleTheme()} className={item(theme === k)}>
              {k === 'light' ? t.nav.light : t.nav.dark}
            </button>
          ))}
        </div>
      </div>
    </div>
  );
}
