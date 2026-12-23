import { useState, type ReactNode } from 'react';
import { Bookmark, Check, Loader2, RefreshCw, X } from 'lucide-react';
import { programLogo } from '../lib/programs';
import { Link, useLocation, useNavigate } from 'react-router-dom';
import { useAuth } from './AuthContext';
import { rememberSave, useData } from './DataContext';
import { STATUSES } from './taxonomy';
import { useAppText } from './text';
import { daysUntil } from './util';
import type { Profile, Status } from './types';

export const inputClass =
  'field-surface';

export function Spinner({ label }: { label?: string }) {
  return (
    <div className="flex items-center justify-center gap-2 py-16 text-sm text-slate-500" role="status">
      <Loader2 className="h-5 w-5 animate-spin text-brand-600" aria-hidden="true" />
      {label}
    </div>
  );
}

export function ErrorState({ onRetry }: { onRetry: () => void }) {
  const { tx } = useAppText();
  return (
    <div className="rounded-3xl border border-rose-200 bg-rose-50 p-8 text-center" role="alert">
      <p className="font-semibold text-rose-800">{tx.loadError}</p>
      <button type="button" onClick={onRetry} className="btn-secondary mt-4 py-2 text-sm">
        <RefreshCw className="h-4 w-4" aria-hidden="true" />
        {tx.retry}
      </button>
    </div>
  );
}

export function Field({ label, htmlFor, error, hint, children }: { label: string; htmlFor?: string; error?: string | null; hint?: string; children: ReactNode }) {
  return (
    <div>
      <label htmlFor={htmlFor} className="mb-1 block text-sm font-semibold text-slate-800">
        {label}
        {hint && <span className="ml-1 font-normal text-slate-500">({hint})</span>}
      </label>
      {children}
      {error && <p className="mt-1 text-xs font-medium text-rose-700">{error}</p>}
    </div>
  );
}

export function Chip({ on, onClick, children, title }: { on: boolean; onClick: () => void; children: ReactNode; title?: string }) {
  return (
    <button
      type="button"
      aria-pressed={on}
      onClick={onClick}
      title={title}
      className={`inline-flex min-h-10 items-center gap-1.5 rounded-lg border px-3.5 text-[0.9375rem] font-medium transition-colors ${
        on ? 'border-brand-700 bg-brand-50 text-brand-900' : 'border-slate-300 bg-white text-slate-700 hover:border-brand-600 hover:text-brand-700'
      }`}
    >
      {on && <Check className="h-3.5 w-3.5" aria-hidden="true" />}
      {children}
    </button>
  );
}

export function ProgramBadge({ program, size = 'md' }: { program: string; size?: 'md' | 'lg' }) {
  const logo = programLogo(program);
  const box = size === 'lg' ? 'h-16 w-24' : 'h-12 w-16';
  if (logo) {
    return (
      <span className={`flex shrink-0 items-center justify-center logo-inset rounded-lg border border-line bg-white p-1.5 ${box}`}>
        <img src={logo} alt="" className="max-h-full max-w-full object-contain" />
      </span>
    );
  }
  return (
    <span className={`flex shrink-0 items-center justify-center rounded-xl bg-brand-900 font-display text-sm font-extrabold text-white ${box}`}>
      {program.slice(0, 2).toUpperCase()}
    </span>
  );
}

export function DeadlineChip({ deadline }: { deadline: string }) {
  const { tx } = useAppText();
  const d = daysUntil(deadline);
  const tone = d < 0 ? 'bg-slate-100 text-slate-500' : d <= 3 ? 'bg-coral-700 text-white' : d <= 7 ? 'bg-amber-100 text-amber-900' : 'bg-slate-100 text-slate-700';
  return (
    <span className={`inline-flex items-center whitespace-nowrap rounded px-2 py-0.5 text-sm font-semibold ${tone}`}>
      {tx.daysLeft(d)}
    </span>
  );
}

const statusTone: Record<Status, string> = {
  saved: 'bg-slate-100 text-slate-700',
  applied: 'bg-brand-100 text-brand-800',
  accepted: 'bg-emerald-100 text-emerald-800',
  rejected: 'bg-rose-100 text-rose-800',
};

export function statusClass(s: Status) {
  return statusTone[s];
}

/** Bookmark toggle that adds/removes an opportunity from the tracker. */
export function SaveButton({ id, withLabel = false, compactOnPhones = false, className = '' }: { id: string; withLabel?: boolean; compactOnPhones?: boolean; className?: string }) {
  const { tx, lang } = useAppText();
  const { opportunities, saved, save, unsave } = useData();
  const { userId } = useAuth();
  const navigate = useNavigate();
  const location = useLocation();
  const [busy, setBusy] = useState(false);
  const item = saved.get(id);
  const on = !!item;
  const base = `inline-flex min-h-11 items-center justify-center gap-2 whitespace-nowrap rounded-lg px-3.5 text-[0.9375rem] font-semibold transition-colors ${className}`;

  // Already applied (or answered): show where it stands. Removing it here would delete the notes.
  if (item && item.status !== 'saved') {
    return (
      <Link to={`/o/${id}`} className={`${base} ${statusClass(item.status)}`}>
        <Check className="h-4 w-4 shrink-0" aria-hidden="true" />
        {STATUSES[item.status][lang]}
      </Link>
    );
  }

  const toggle = async () => {
    // Guests sign up first, then come back to this page.
    if (!userId) {
      rememberSave(id);
      return navigate('/register', { state: { from: location.pathname + location.search } });
    }
    // Notes and ticked steps go with it, so ask first.
    if (item && (item.note?.trim() || item.checklist?.length)) {
      const title = opportunities?.find((o) => o.id === id)?.title ?? '';
      if (!confirm(tx.tracker.confirmRemove(title))) return;
    }
    setBusy(true);
    try {
      if (on) await unsave(id);
      else await save(id);
    } catch (err) {
      console.error('[save] failed', err);
      alert(tx.saveError);
    } finally {
      setBusy(false);
    }
  };

  return (
    <button
      type="button"
      onClick={toggle}
      disabled={busy}
      aria-pressed={on}
      aria-label={on ? tx.card.saved : tx.card.save}
      className={`${base} border disabled:opacity-60 ${on ? 'border-brand-200 bg-brand-50 text-brand-800' : 'border-slate-300 bg-white text-ink hover:border-brand-600 hover:text-brand-700'}`}
    >
      <Bookmark className={`h-4 w-4 ${on ? 'fill-current' : ''}`} aria-hidden="true" />
      {withLabel && <span className={compactOnPhones ? 'max-sm:sr-only' : ''}>{on ? tx.card.saved : tx.card.save}</span>}
    </button>
  );
}

/** Profile photo, or initials on a gradient when there's none (or it fails to load). */
export function Avatar({ profile, className = 'h-9 w-9 text-xs' }: { profile: Pick<Profile, 'avatar_url' | 'full_name' | 'email'> | null; className?: string }) {
  const [broken, setBroken] = useState<string | null>(null);
  const url = profile?.avatar_url ?? '';
  const initials = (profile?.full_name || profile?.email || '?')
    .split(/\s+/)
    .map((w) => w[0])
    .join('')
    .slice(0, 2)
    .toUpperCase();
  if (url && broken !== url) {
    // no-referrer: Google profile pictures refuse requests from other sites' referrers.
    return <img src={url} alt="" referrerPolicy="no-referrer" onError={() => setBroken(url)} className={`shrink-0 rounded-full object-cover ${className}`} />;
  }
  return (
    <span className={`flex shrink-0 items-center justify-center rounded-full bg-brand-700 font-bold text-white ${className}`} aria-hidden="true">
      {initials}
    </span>
  );
}

// Closed this visit even when storage is blocked.
const closedThisVisit = new Set<string>();

/**
 * Notices the user closed stay closed: remembered per user in this browser.
 * Losing them (private window, cleared storage) only means a notice shows again.
 * Read on every render, so a changing key (e.g. "newest item" ids) works.
 */
export function useDismissed(key: string): [boolean, () => void] {
  const { userId } = useAuth();
  const [, rerender] = useState(0);
  const storageKey = `openly_dismissed:${userId ?? 'guest'}`;
  const read = (): string[] => {
    try {
      return JSON.parse(localStorage.getItem(storageKey) ?? '[]') as string[];
    } catch {
      return [];
    }
  };
  const id = `${storageKey}|${key}`;
  const dismissed = closedThisVisit.has(id) || read().includes(key);
  const dismiss = () => {
    closedThisVisit.add(id);
    try {
      const list = read();
      if (!list.includes(key)) localStorage.setItem(storageKey, JSON.stringify([...list.slice(-50), key]));
    } catch {
      /* storage blocked: stays hidden for this visit */
    }
    rerender((n) => n + 1);
  };
  return [dismissed, dismiss];
}

const noticeTones = {
  brand: { box: 'border-brand-100 bg-brand-50', icon: 'bg-white text-brand-700', text: 'text-brand-950' },
  violet: { box: 'border-brand-100 bg-brand-50', icon: 'bg-white text-brand-700', text: 'text-brand-950' },
  amber: { box: 'border-amber-200 bg-amber-50/70', icon: 'bg-white text-amber-600', text: 'text-amber-950' },
};

/** One-line information strip with an optional action and a close button. */
export function Notice({
  tone = 'brand',
  icon,
  children,
  action,
  onClose,
}: {
  tone?: keyof typeof noticeTones;
  icon: ReactNode;
  children: ReactNode;
  action?: ReactNode;
  onClose?: () => void;
}) {
  const { tx } = useAppText();
  const t = noticeTones[tone];
  return (
    <div className={`flex items-center gap-3 rounded-2xl border px-3 py-2.5 sm:px-4 ${t.box}`}>
      <span className={`flex h-8 w-8 shrink-0 items-center justify-center rounded-full ${t.icon}`}>{icon}</span>
      <div className={`min-w-0 flex-1 text-sm font-medium sm:flex sm:items-center sm:gap-3 ${t.text}`}>
        <p className="flex-1">{children}</p>
        {action && <div className="mt-2 shrink-0 sm:mt-0">{action}</div>}
      </div>
      {onClose && (
        <button
          type="button"
          onClick={onClose}
          aria-label={tx.close}
          title={tx.close}
          className="shrink-0 self-start rounded-full p-2 text-slate-400 hover:bg-white hover:text-slate-700 sm:self-center"
        >
          <X className="h-4 w-4" aria-hidden="true" />
        </button>
      )}
    </div>
  );
}
