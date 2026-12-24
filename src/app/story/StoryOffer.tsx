import { useState } from 'react';
import { X } from 'lucide-react';
import { useLang } from '../../i18n';
import type { Opportunity, Status } from '../types';
import { storiesAbout } from './draw';
import { StoryDialog } from './StoryDialog';

const COPY = {
  az: { applied: 'Uğurlar! Dostların da bilsin?', accepted: 'Təbriklər! Dostların da bilsin?', make: 'Story hazırla', close: 'Bağla' },
  en: { applied: 'Good luck! Tell your friends?', accepted: 'Congratulations! Tell your friends?', make: 'Make a story', close: 'Close' },
};

/** After good news: offers to tell others. Shown by the page right after the status was changed. */
export function StoryOffer({ o, status, onClose }: { o: Opportunity; status: Status; onClose: () => void }) {
  const { lang } = useLang();
  const t = COPY[lang];
  const [open, setOpen] = useState(false);
  if (status !== 'applied' && status !== 'accepted') return null;
  return (
    <div role="status" className="flex flex-wrap items-center gap-x-3 gap-y-1 rounded-xl bg-emerald-50 py-1.5 pl-4 pr-1.5 text-emerald-900 animate-[rise_0.25s_var(--ease-openly)]">
      <span className="flex-1 font-medium">{t[status]}</span>
      <span className="flex items-center">
        <button type="button" onClick={() => setOpen(true)} className="min-h-11 whitespace-nowrap px-2 font-semibold underline underline-offset-4">
          {t.make}
        </button>
        <button type="button" onClick={onClose} aria-label={t.close} className="flex h-11 w-11 items-center justify-center rounded-full hover:bg-emerald-100">
          <X className="h-4 w-4" aria-hidden="true" />
        </button>
      </span>
      {open && <StoryDialog stories={storiesAbout(o, lang)} first={status} onClose={() => setOpen(false)} />}
    </div>
  );
}
