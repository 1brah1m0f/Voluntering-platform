import { useState } from 'react';
import { Images } from 'lucide-react';
import { useAppText } from '../text';
import type { Story } from './draw';
import { StoryDialog } from './StoryDialog';

/** Makes a picture for a story. At the top of a page, where people see it. */
export function StoryButton({ stories, className = '' }: { stories: Story[]; className?: string }) {
  const { tx } = useAppText();
  const [open, setOpen] = useState(false);
  return (
    <>
      <button
        type="button"
        onClick={() => setOpen(true)}
        className={`inline-flex min-h-10 items-center gap-2 rounded-full bg-white px-4 text-sm font-semibold text-ink shadow-card transition-colors hover:bg-brand-50 ${className}`}
      >
        <Images className="h-4.5 w-4.5 text-brand-700" aria-hidden="true" />
        {tx.share.storyShort}
      </button>
      {open && <StoryDialog stories={stories} onClose={() => setOpen(false)} />}
    </>
  );
}
