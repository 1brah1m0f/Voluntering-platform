import { useEffect, useMemo, useRef, useState } from 'react';
import type { Opportunity, OpportunityInput } from '../types';
import { parseOpportunityJson } from '../importOpportunities';

interface Props {
  /** Already on the platform: the same link is not added twice. */
  existing: Opportunity[];
  /** Same call the form uses to save, e.g. (input) => backend.createOpportunity(input). */
  create: (input: OpportunityInput) => Promise<unknown>;
  /** Called after at least one item was saved, so the list can reload. */
  onDone: () => void;
  onClose: () => void;
}

const EXAMPLE = `{
  "title": "Digital Content & Pedagogical Practices",
  "program": "SALTO",
  "country": "Bolqarıstan",
  "city": "Bansko",
  "deadline": "2026-10-19",
  "startDate": "2026-11-26",
  "endDate": "2026-12-02",
  "costs": "full",
  "link": "https://www.salto-youth.net/...",
  "description": "..."
}`;

export default function JsonImportDialog({ existing, create, onDone, onClose }: Props) {
  const [text, setText] = useState('');
  const [busy, setBusy] = useState(false);
  const [saveErrors, setSaveErrors] = useState<string[]>([]);
  const [savedCount, setSavedCount] = useState<number | null>(null);

  const parsed = useMemo(() => (text.trim() ? parseOpportunityJson(text) : null), [text]);
  // Also covers a second press after some entries failed: the saved ones are on the list by then.
  const [added, setAdded] = useState<string[]>([]);
  const result = useMemo(() => {
    if (!parsed) return null;
    const known = new Set([...existing.map((o) => o.url), ...added]);
    const items: OpportunityInput[] = [];
    const errors = [...parsed.errors];
    for (const item of parsed.items) {
      if (known.has(item.url)) errors.push(`${item.title}: bu link artıq platformada var, əlavə olunmayacaq`);
      else items.push(item);
      known.add(item.url);
    }
    return { items, errors };
  }, [parsed, existing, added]);
  const live = result?.items.filter((i) => i.published).length ?? 0;

  const dialog = useRef<HTMLDialogElement>(null);
  useEffect(() => dialog.current?.showModal(), []);
  const canImport = !!result && result.items.length > 0 && !busy;

  async function runImport() {
    if (!result || result.items.length === 0) return;
    setBusy(true);
    setSaveErrors([]);
    setSavedCount(null);
    const failed: string[] = [];
    let saved = 0;
    for (const item of result.items) {
      try {
        await create(item);
        saved += 1;
        setAdded((urls) => [...urls, item.url]);
      } catch (e) {
        const msg = e instanceof Error ? e.message : 'naməlum xəta';
        failed.push(`${item.title}: ${msg}`);
      }
    }
    setBusy(false);
    setSavedCount(saved);
    setSaveErrors(failed);
    if (saved > 0) onDone();
    if (failed.length === 0) {
      setText('');
      onClose();
    }
  }

  return (
    <dialog
      ref={dialog}
      aria-label="JSON-dan əlavə et"
      onCancel={(e) => {
        e.preventDefault();
        if (!busy) onClose();
      }}
      className="m-auto max-h-[90dvh] w-[calc(100%-2rem)] max-w-2xl overflow-y-auto rounded-2xl bg-white p-5 text-ink shadow-soft backdrop:bg-black/40"
    >
      <div>
        <div className="flex items-start justify-between gap-4">
          <div>
            <h2 className="text-lg font-semibold">JSON-dan əlavə et</h2>
            <p className="mt-1 text-sm text-slate-600">
              Bir obyekt və ya obyektlərin massivini yapışdırın. Hər fürsət ayrıca yoxlanılır.
            </p>
          </div>
          <button
            type="button"
            onClick={onClose}
            className="h-10 w-10 shrink-0 rounded-full text-slate-600 hover:bg-slate-100"
            aria-label="Bağla"
          >
            ✕
          </button>
        </div>

        <textarea
          value={text}
          onChange={(e) => setText(e.target.value)}
          placeholder={EXAMPLE}
          spellCheck={false}
          aria-label="JSON"
          className="field-surface mt-4 h-64 p-3 font-mono text-xs"
        />

        {result && (
          <div className="mt-3 space-y-2 text-sm">
            {result.items.length > 0 && (
              <p className="text-emerald-700">
                {result.items.length} fürsət hazırdır:{' '}
                {result.items.map((i) => i.title).join(', ')}
              </p>
            )}
            {live > 0 && (
              <p className="text-slate-700">
                {live} fürsət saytda dərhal görünəcək. Qaralama kimi saxlamaq üçün <code>"published": false</code> yaz.
              </p>
            )}
            {result.errors.length > 0 && (
              <ul className="list-disc space-y-1 pl-5 text-red-700">
                {result.errors.map((err) => (
                  <li key={err}>{err}</li>
                ))}
              </ul>
            )}
          </div>
        )}

        {savedCount !== null && (
          <p className="mt-3 text-sm text-slate-700">{savedCount} fürsət yadda saxlanıldı.</p>
        )}
        {saveErrors.length > 0 && (
          <ul className="mt-2 list-disc space-y-1 pl-5 text-sm text-red-700">
            {saveErrors.map((err) => (
              <li key={err}>{err}</li>
            ))}
          </ul>
        )}

        <div className="mt-5 flex justify-end gap-2">
          <button
            type="button"
            onClick={onClose}
            className="btn-secondary"
          >
            Ləğv et
          </button>
          <button
            type="button"
            onClick={runImport}
            disabled={!canImport}
            className="btn-primary disabled:opacity-50"
          >
            {busy ? 'Əlavə olunur…' : result && result.items.length > 1 ? `${result.items.length} fürsəti əlavə et` : 'Əlavə et'}
          </button>
        </div>
      </div>
    </dialog>
  );
}
