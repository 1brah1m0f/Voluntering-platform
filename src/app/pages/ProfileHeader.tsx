import { useRef, useState, type ChangeEvent } from 'react';
import { Camera, Loader2 } from 'lucide-react';
import { useAuth } from '../AuthContext';
import { backend } from '../backend';
import { THEMES } from '../personal';
import { useAppText } from '../text';
import { Avatar } from '../ui';
import { squareImage } from '../util';
import { ThemeButton } from './ProfileParts';

/**
 * Photo, name, headline and plan at the top of the account page. The photo saves immediately.
 * The regular profile also passes how complete it is; /student/profile doesn't.
 */
export function ProfileHeader({ progress }: { progress?: number }) {
  const { tx } = useAppText();
  const { profile, setProfile } = useAuth();
  const fileRef = useRef<HTMLInputElement>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState(false);
  if (!profile) return null;

  const change = async (image: Blob | null) => {
    setBusy(true);
    setError(false);
    try {
      setProfile(await backend.setAvatar(image));
    } catch (err) {
      console.error('[profile] photo failed', err);
      setError(true);
    } finally {
      setBusy(false);
    }
  };

  const pick = async (e: ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    e.target.value = ''; // allow picking the same file again
    if (!file) return;
    try {
      await change(await squareImage(file));
    } catch (err) {
      console.error('[profile] could not read image', err);
      setError(true);
    }
  };

  const theme = THEMES[profile.prefs?.theme ?? 'teal'] ?? THEMES.teal;
  const p = profile.prefs ?? {};
  // A line about what they do, from the structured profile, when there's no headline.
  const studyLine = [p.occupation ? tx.profile.occupations[p.occupation] : '', p.school, p.field].filter(Boolean).join(', ');

  return (
    <div className="overflow-hidden rounded-3xl border border-slate-200 bg-white">
      {/* Cover in the colour the user picked. */}
      <div className={`relative h-20 sm:h-24 ${theme.cover}`}>
        <ThemeButton />
      </div>
    <div className="flex items-start gap-4 px-5 pb-5 sm:gap-5 sm:px-6 sm:pb-6">
      <div className="relative -mt-10 shrink-0 sm:-mt-12">
        <Avatar profile={profile} className="h-20 w-20 text-2xl ring-4 ring-white sm:h-24 sm:w-24" />
        <button
          type="button"
          onClick={() => fileRef.current?.click()}
          disabled={busy}
          title={tx.profile.changePhoto}
          aria-label={tx.profile.changePhoto}
          className="absolute -bottom-1 -right-1 flex h-9 w-9 items-center justify-center rounded-full border-2 border-white bg-brand-700 text-white shadow-sm transition hover:bg-brand-800 disabled:opacity-60"
        >
          {busy ? <Loader2 className="h-4 w-4 animate-spin" aria-hidden="true" /> : <Camera className="h-4 w-4" aria-hidden="true" />}
        </button>
        <input ref={fileRef} type="file" accept="image/jpeg,image/png,image/webp" onChange={pick} className="hidden" />
      </div>
      <div className="min-w-0 flex-1 pt-3">
        <h1 className="truncate text-xl font-extrabold tracking-tight sm:text-2xl">{profile.full_name || profile.email}</h1>
        {(profile.headline || studyLine) && <p className="mt-0.5 text-sm font-medium text-slate-600">{profile.headline || studyLine}</p>}
        <p className="mt-0.5 truncate text-sm text-slate-500">{profile.email}</p>
        <div className="mt-2 flex flex-wrap items-center gap-2">
          {profile.avatar_url && (
            <button type="button" onClick={() => change(null)} disabled={busy} className="text-xs font-semibold text-slate-500 hover:text-rose-600">
              {tx.profile.removePhoto}
            </button>
          )}
        </div>
        {progress !== undefined && progress < 100 && (
          <div className="mt-3 max-w-xs">
            <p className="text-xs font-semibold text-slate-600">{tx.profile.completeness(progress)}</p>
            <div className="mt-1 h-1.5 overflow-hidden rounded-full bg-paper" aria-hidden="true">
              <div className="h-full rounded-full bg-brand-700 transition-all" style={{ width: `${progress}%` }} />
            </div>
          </div>
        )}
        {error && (
          <p role="alert" className="mt-2 text-xs font-medium text-rose-700">
            {tx.profile.photoError}
          </p>
        )}
      </div>
    </div>
    </div>
  );
}
