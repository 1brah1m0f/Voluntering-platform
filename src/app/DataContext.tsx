import { createContext, useCallback, useContext, useEffect, useMemo, useState, type ReactNode } from 'react';
import { Link } from 'react-router-dom';
import { X } from 'lucide-react';
import { backend } from './backend';
import { FreeLimitError, type Opportunity, type SavedItem, type Status } from './types';
import { useAppText } from './text';
import { useAuth } from './AuthContext';

interface DataState {
  opportunities: Opportunity[] | null;
  saved: Map<string, SavedItem>;
  error: boolean;
  reload: () => Promise<void>;
  /** Returns false when blocked by the free-plan limit (a dialog is shown). */
  save: (id: string) => Promise<boolean>;
  unsave: (id: string) => Promise<void>;
  setStatus: (id: string, status: Status) => Promise<void>;
  setShareContact: (id: string, share: boolean) => Promise<void>;
  updateTracking: (id: string, patch: { checklist?: string[]; note?: string }) => Promise<void>;
  /** Keep the cache in sync after admin edits. */
  upsertOpportunity: (o: Opportunity) => void;
  removeOpportunity: (id: string) => void;
}

// A guest pressed "Save": remembered in this tab until they have signed in.
const PENDING_SAVE = 'openly_pending_save';
export function rememberSave(id: string) {
  try {
    sessionStorage.setItem(PENDING_SAVE, id);
  } catch {
    /* storage blocked: they press Save again */
  }
}
function takePendingSave(): string | null {
  try {
    const id = sessionStorage.getItem(PENDING_SAVE);
    sessionStorage.removeItem(PENDING_SAVE);
    return id;
  } catch {
    return null;
  }
}

type Toast = { text: string; undo?: () => void };

const DataContext = createContext<DataState | null>(null);

export function DataProvider({ children }: { children: ReactNode }) {
  const { tx } = useAppText();
  const [opportunities, setOpportunities] = useState<Opportunity[] | null>(null);
  const [saved, setSaved] = useState<Map<string, SavedItem>>(new Map());
  const [error, setError] = useState(false);
  const [limitOpen, setLimitOpen] = useState(false);
  const [toast, setToast] = useState<Toast | null>(null);
  useEffect(() => {
    if (!toast) return;
    const timer = window.setTimeout(() => setToast(null), 6000);
    return () => window.clearTimeout(timer);
  }, [toast]);

  const { userId } = useAuth();

  // Guests browse the public list; saved items exist only for signed-in users.
  const reload = useCallback(async () => {
    setError(false);
    // Finish the save a guest started before signing up, so the list below already has it.
    const pending = userId ? takePendingSave() : null;
    if (pending) {
      try {
        await backend.save(pending);
        setToast({ text: tx.toast.saved });
      } catch (err) {
        console.error('[save] pending save failed', err); // already saved, or no longer open
      }
    }
    try {
      const [opps, items] = await Promise.all([backend.listOpportunities(), userId ? backend.listSaved() : Promise.resolve([])]);
      setOpportunities(opps);
      setSaved(new Map(items.map((s) => [s.opportunity_id, s])));
    } catch (err) {
      console.error('[data] load failed', err);
      setError(true);
    }
  }, [userId]); // eslint-disable-line react-hooks/exhaustive-deps

  useEffect(() => {
    void reload();
  }, [reload]);

  const save = useCallback(async (id: string) => {
    try {
      const item = await backend.save(id);
      setSaved((m) => new Map(m).set(id, item));
      setToast({ text: tx.toast.saved });
      return true;
    } catch (err) {
      if (err instanceof FreeLimitError) {
        setLimitOpen(true);
        return false;
      }
      throw err;
    }
  }, [tx]);

  const unsave = useCallback(async (id: string) => {
    await backend.unsave(id);
    setSaved((m) => {
      const next = new Map(m);
      next.delete(id);
      return next;
    });
    setToast({
      text: tx.toast.removed,
      undo: () => void save(id).catch((err) => console.error('[save] undo failed', err)),
    });
  }, [save, tx]);

  const setStatus = useCallback(async (id: string, status: Status) => {
    await backend.setStatus(id, status);
    setSaved((m) => {
      const cur = m.get(id);
      return cur ? new Map(m).set(id, { ...cur, status, share_contact: cur.status === status ? cur.share_contact : false, updated_at: new Date().toISOString() }) : m;
    });
  }, []);

  const setShareContact = useCallback(async (id: string, share: boolean) => {
    await backend.setShareContact(id, share);
    setSaved((m) => {
      const cur = m.get(id);
      return cur ? new Map(m).set(id, { ...cur, share_contact: share }) : m;
    });
  }, []);

  const updateTracking = useCallback(async (id: string, patch: { checklist?: string[]; note?: string }) => {
    // Optimistic: checkboxes should respond instantly; roll back if the save fails.
    let before: SavedItem | undefined;
    setSaved((m) => {
      before = m.get(id);
      return before ? new Map(m).set(id, { ...before, ...patch }) : m;
    });
    try {
      await backend.updateTracking(id, patch);
    } catch (err) {
      setSaved((m) => (before ? new Map(m).set(id, before) : m));
      throw err;
    }
  }, []);

  const upsertOpportunity = useCallback((o: Opportunity) => {
    setOpportunities((list) => {
      const rest = (list ?? []).filter((x) => x.id !== o.id);
      return [...rest, o].sort((a, b) => a.deadline.localeCompare(b.deadline));
    });
  }, []);

  const removeOpportunity = useCallback((id: string) => {
    setOpportunities((list) => (list ?? []).filter((x) => x.id !== id));
    setSaved((m) => {
      const next = new Map(m);
      next.delete(id);
      return next;
    });
  }, []);

  const value = useMemo(
    () => ({ opportunities, saved, error, reload, save, unsave, setStatus, setShareContact, updateTracking, upsertOpportunity, removeOpportunity }),
    [opportunities, saved, error, reload, save, unsave, setStatus, setShareContact, updateTracking, upsertOpportunity, removeOpportunity],
  );

  return (
    <DataContext.Provider value={value}>
      {children}
      {toast && (
        <div role="status" className="fixed inset-x-4 top-18 z-60 md:bottom-6 md:top-auto mx-auto flex max-w-md items-center gap-3 rounded-lg bg-[#1a1a1a] py-2 pl-4 pr-2 text-[#fff] shadow-soft print:hidden">
          <span className="flex-1 text-[0.9375rem]">{toast.text}</span>
          {toast.undo ? (
            <button
              type="button"
              onClick={() => {
                toast.undo?.();
                setToast(null);
              }}
              className="min-h-10 rounded-md px-3 text-[0.9375rem] font-semibold text-sun hover:bg-white/10"
            >
              {tx.toast.undo}
            </button>
          ) : (
            <Link to="/app/tracker" onClick={() => setToast(null)} className="flex min-h-10 items-center rounded-md px-3 text-[0.9375rem] font-semibold text-sun hover:bg-white/10">
              {tx.toast.open}
            </Link>
          )}
          <button type="button" onClick={() => setToast(null)} aria-label={tx.close} className="flex h-10 w-10 items-center justify-center rounded-md hover:bg-white/10">
            <X className="h-4 w-4" aria-hidden="true" />
          </button>
        </div>
      )}
      {limitOpen && (
        <div className="fixed inset-0 z-70 flex items-center justify-center bg-slate-900/50 p-4" role="dialog" aria-modal="true" aria-labelledby="limit-title">
          <div className="w-full max-w-sm rounded-2xl bg-white p-6 shadow-soft">
            <h2 id="limit-title" className="text-xl font-bold">
              {tx.limit.title}
            </h2>
            <p className="mt-2 text-slate-600">{tx.limit.text}</p>
            <div className="mt-6 flex flex-col gap-2">
              <Link to="/app/tracker" onClick={() => setLimitOpen(false)} className="btn-primary w-full">
                {tx.limit.manage}
              </Link>
              <button type="button" onClick={() => setLimitOpen(false)} className="btn-secondary w-full">
                {tx.limit.ok}
              </button>
            </div>
          </div>
        </div>
      )}
    </DataContext.Provider>
  );
}

export function useData() {
  const ctx = useContext(DataContext);
  if (!ctx) throw new Error('useData must be used inside <DataProvider>');
  return ctx;
}
