import { useEffect, useRef, useState } from 'react';
import { Check, Download, Share, X } from 'lucide-react';
import { useLang } from '../../i18n';
import { Chip } from '../ui';
import { LOOKS, SCALE, drawStory, type Look, type Story } from './draw';

const COPY = {
  az: { title: 'Story hazırla', share: 'Paylaş', save: 'Şəkli yüklə', wait: 'Hazırlanır…', copied: 'Link kopyalandı. Story-də Link stikerinə yapışdır.', failed: 'Şəkil hazırlanmadı. Yenidən cəhd et.', color: 'Rəng', close: 'Bağla' },
  en: { title: 'Make a story', share: 'Share', save: 'Download picture', wait: 'Preparing…', copied: 'Link copied. Paste it into the Link sticker of your story.', failed: 'The picture could not be made. Try again.', color: 'Colour', close: 'Close' },
};

/** Phones hand the picture to Instagram and others; computers save it. */
const canShare = () => {
  try {
    return navigator.canShare?.({ files: [new File([], 'openly.png', { type: 'image/png' })] }) === true && window.matchMedia('(pointer: coarse)').matches;
  } catch {
    return false;
  }
};

/** Chooses what the picture says and its colour, and gives it to Instagram or anywhere else. */
export function StoryDialog({ stories, first, onClose }: { stories: Story[]; first?: string; onClose: () => void }) {
  const { lang } = useLang();
  const t = COPY[lang];
  const dialog = useRef<HTMLDialogElement>(null);
  const canvas = useRef<HTMLCanvasElement>(null);
  const [id, setId] = useState(first && stories.some((s) => s.id === first) ? first : stories[0].id);
  const [look, setLook] = useState<Look>('blue');
  const [busy, setBusy] = useState(false);
  const [note, setNote] = useState('');
  const [share] = useState(canShare);
  const story = stories.find((s) => s.id === id) ?? stories[0];
  // The same words draw the same picture, however often the page around it renders.
  const key = JSON.stringify(story);

  useEffect(() => {
    if (!dialog.current?.open) dialog.current?.showModal();
  }, []);

  useEffect(() => {
    let live = true;
    // Drawn aside and shown when ready, so the picture never flashes half done.
    const next = document.createElement('canvas');
    drawStory(next, JSON.parse(key) as Story, look).then(
      () => {
        const c = canvas.current;
        if (!live || !c) return;
        [c.width, c.height] = [next.width, next.height];
        c.getContext('2d')!.drawImage(next, 0, 0);
      },
      (err) => {
        console.error('[story] drawing failed', err);
        if (live) setNote(COPY[lang].failed);
      },
    );
    return () => {
      live = false;
    };
  }, [key, look, lang]);

  const send = async () => {
    setBusy(true);
    try {
      const blob = await new Promise<Blob | null>((done) => canvas.current!.toBlob(done, 'image/png'));
      if (!blob) throw new Error('no picture');
      const copied = navigator.clipboard?.writeText(story.link).then(() => setNote(t.copied), () => undefined);
      if (share) {
        await navigator.share({ files: [new File([blob], 'openly-story.png', { type: 'image/png' })] });
      } else {
        const url = URL.createObjectURL(blob);
        const a = document.createElement('a');
        a.href = url;
        a.download = 'openly-story.png';
        a.click();
        setTimeout(() => URL.revokeObjectURL(url), 1000);
      }
      await copied;
    } catch (err) {
      // Closing the share sheet is not a failure.
      if (!(err instanceof DOMException && err.name === 'AbortError')) {
        console.error('[story] sharing failed', err);
        setNote(t.failed);
      }
    } finally {
      setBusy(false);
    }
  };

  return (
    <dialog
      ref={dialog}
      aria-labelledby="story-title"
      onClose={onClose}
      onClick={(e) => e.target === e.currentTarget && dialog.current?.close()}
      className="m-auto h-dvh max-h-none w-full max-w-none bg-paper p-0 text-slate-700 backdrop:bg-[#1a1a1a]/60 sm:h-[min(56rem,94dvh)] sm:max-w-md sm:rounded-2xl"
    >
      <div className="flex h-full flex-col">
        <header className="band flex h-14 shrink-0 items-center justify-between pl-4 pr-1.5">
          <h2 id="story-title" className="text-lg font-bold text-[#fff]">
            {t.title}
          </h2>
          <button type="button" onClick={() => dialog.current?.close()} aria-label={t.close} className="flex h-11 w-11 items-center justify-center rounded-full hover:bg-[#fff]/10">
            <X className="h-5 w-5" aria-hidden="true" />
          </button>
        </header>
        <div className="flex min-h-0 flex-1 items-center justify-center p-4 pb-2">
          <canvas
            ref={canvas}
            width={360 * SCALE}
            height={640 * SCALE}
            role="img"
            aria-label={[story.lead, story.big, story.headline, story.text].filter(Boolean).join(' ')}
            className="aspect-[9/16] max-h-full max-w-full rounded-2xl"
          />
        </div>
        {stories.length > 1 && (
          <ul className="flex shrink-0 gap-2 overflow-x-auto px-4 py-1.5 [scrollbar-width:none] sm:flex-wrap sm:justify-center">
            {stories.map((s) => (
              <li key={s.id} className="shrink-0">
                <Chip on={s.id === story.id} onClick={() => setId(s.id)}>
                  {s.name}
                </Chip>
              </li>
            ))}
          </ul>
        )}
        <div role="radiogroup" aria-label={t.color} className="flex shrink-0 justify-center gap-2 py-1.5">
          {(Object.keys(LOOKS) as Look[]).map((k) => (
            <button key={k} type="button" role="radio" aria-checked={look === k} aria-label={LOOKS[k].name[lang]} title={LOOKS[k].name[lang]} onClick={() => setLook(k)} className="flex h-11 w-11 items-center justify-center rounded-full">
              <span className={`flex h-8 w-8 items-center justify-center rounded-full border ${look === k ? 'border-transparent ring-3 ring-brand-600' : 'border-slate-400'}`} style={{ background: LOOKS[k].paper }}>
                {look === k && <Check className="h-4 w-4" style={{ color: LOOKS[k].ink }} aria-hidden="true" />}
              </span>
            </button>
          ))}
        </div>
        <div className="shrink-0 px-4 pb-[calc(0.75rem+env(safe-area-inset-bottom))] pt-1.5">
          <button type="button" onClick={send} disabled={busy} className="btn-primary min-h-12 w-full">
            {share ? <Share className="h-5 w-5" aria-hidden="true" /> : <Download className="h-5 w-5" aria-hidden="true" />}
            {busy ? t.wait : share ? t.share : t.save}
          </button>
          <p role="status" className="mt-1.5 min-h-5 text-center text-sm text-slate-600">
            {note}
          </p>
        </div>
      </div>
    </dialog>
  );
}
