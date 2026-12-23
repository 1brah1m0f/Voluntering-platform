import { useEffect, useId, useState } from 'react';
import { useNavigate, useSearchParams } from 'react-router-dom';
import { Loader2 } from 'lucide-react';
import { safeReturnPath } from '../../lib/navigation';
import { useAuth } from '../AuthContext';
import { backend } from '../backend';
import { INTERESTS, INTEREST_IDS } from '../taxonomy';
import { useAppText } from '../text';
import { Chip, Field, Spinner, inputClass } from '../ui';

/** After sign-up: two questions that change what the list shows. Both can be skipped; the rest is in the profile. */
export default function OnboardingPage() {
  const { tx, lang } = useAppText();
  const { profile, setProfile } = useAuth();
  const navigate = useNavigate();
  const [params] = useSearchParams();
  const uid = useId();
  const [interests, setInterests] = useState<string[]>([]);
  const [birthYear, setBirthYear] = useState<number | undefined>();
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState(false);

  useEffect(() => {
    if (!profile) return;
    setInterests(profile.interests);
    setBirthYear(profile.prefs?.birth_year);
  }, [profile?.id]); // eslint-disable-line react-hooks/exhaustive-deps

  if (!profile) return <Spinner label={tx.loading} />;

  const rawNext = params.get('next');
  const leave = () => navigate(rawNext ? safeReturnPath(rawNext) : '/app/home', { replace: true });
  const save = async () => {
    setBusy(true);
    setError(false);
    try {
      setProfile(await backend.updateProfile({ interests, prefs: { ...(profile.prefs ?? {}), birth_year: birthYear } }));
      leave();
    } catch (err) {
      console.error('[onboarding] save failed', err);
      setError(true);
      setBusy(false);
    }
  };
  const thisYear = new Date().getFullYear();

  return (
    <div className="mx-auto max-w-xl py-4 sm:py-10">
      <h1 className="page-title">{tx.profile.onboardingTitle}</h1>
      <p className="mt-2 text-slate-600">{tx.profile.onboardingSub}</p>
      <div className="mt-6 flex flex-wrap gap-2">
        {INTEREST_IDS.map((id) => (
          <Chip key={id} on={interests.includes(id)} onClick={() => setInterests((cur) => (cur.includes(id) ? cur.filter((x) => x !== id) : [...cur, id]))}>
            {INTERESTS[id][lang]}
          </Chip>
        ))}
      </div>
      <div className="mt-8 max-w-xs">
        <Field label={tx.profile.birthYear} htmlFor={`${uid}-birth`}>
          <select id={`${uid}-birth`} value={birthYear ?? ''} onChange={(e) => setBirthYear(Number(e.target.value) || undefined)} className={inputClass}>
            <option value="">{tx.profile.birthYearPh}</option>
            {Array.from({ length: 50 }, (_, k) => thisYear - 12 - k).map((y) => (
              <option key={y} value={y}>
                {y}
              </option>
            ))}
          </select>
        </Field>
        <p className="mt-1.5 text-sm text-slate-600">{tx.profile.onboardingAge}</p>
      </div>
      {error && (
        <p role="alert" className="mt-4 font-medium text-rose-700">
          {tx.saveError}
        </p>
      )}
      <div className="mt-8 flex gap-2">
        <button type="button" onClick={save} disabled={busy} className="btn-primary flex-1 sm:flex-none sm:px-10!">
          {busy && <Loader2 className="h-5 w-5 animate-spin" aria-hidden="true" />}
          {tx.profile.continue}
        </button>
        <button type="button" onClick={leave} className="min-h-11 px-5 font-semibold text-slate-600 hover:text-ink">
          {tx.profile.skip}
        </button>
      </div>
    </div>
  );
}
