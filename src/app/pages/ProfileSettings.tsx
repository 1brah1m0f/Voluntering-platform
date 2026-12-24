import { useState, type FormEvent } from 'react';
import { Bell, Globe, KeyRound, Loader2, LogOut, Trash2, UserRound } from 'lucide-react';
import { useNavigate } from 'react-router-dom';
import { useLang } from '../../i18n';
import { useAuth } from '../AuthContext';
import { backend, BackendError } from '../backend';
import { useAppText } from '../text';
import { inputClass } from '../ui';
import { NewPasswordForm } from './AuthPages';
import { Section } from './ProfileParts';

/** ?tab=settings: the account, emails, the password and leaving for good. */
export function SettingsTab() {
  const { tx } = useAppText();
  const [changed, setChanged] = useState(false);
  return (
    <div className="mt-5 space-y-5">
      <AccountSettings />
      <NotificationSettings />
      <Section Icon={KeyRound} title={tx.profile.security} sub={tx.profile.securityHint}>
        <NewPasswordForm submitLabel={tx.auth.savePassword} onDone={() => setChanged(true)} />
        {changed && (
          <p role="status" className="mt-3 rounded-xl bg-emerald-50 px-3 py-2 text-sm font-medium text-emerald-800">
            {tx.auth.passwordChanged}
          </p>
        )}
      </Section>
      <DeleteAccount />
    </div>
  );
}

const DELETE = {
  az: {
    title: 'Hesabı sil', sub: 'Profilin və bütün məlumatların həmişəlik silinir.', open: 'Hesabımı silmək istəyirəm',
    what: 'Bunlar saytdan da, tətbiqdən də silinir:', list: ['Profilin, şəklin və CV məlumatların', 'Siyahın, qeydlərin, məktubların və axtarışların', 'Sual-cavabda yazdıqların, icma profilin və izləmələrin'],
    warn: 'Geri qaytarmaq mümkün olmayacaq. Müraciət etdiyin proqramlara təsir etmir.', word: 'sil', type: 'Təsdiq üçün “sil” yaz', go: 'Hesabı həmişəlik sil', cancel: 'Ləğv et',
    admin: 'Admin hesabı saytdan silinmir. Əvvəlcə admin hüququnu başqasına ver.', failed: 'Hesab silinmədi. Bir az sonra yenidən cəhd et və ya bizə yaz.',
  },
  en: {
    title: 'Delete account', sub: 'Your profile and all your data are deleted for good.', open: 'I want to delete my account',
    what: 'This is deleted from the site and from the app:', list: ['Your profile, photo and CV details', 'Your list, notes, letters and searches', 'Your questions and answers, community profile and follows'],
    warn: 'It cannot be undone. Programmes you applied to are not affected.', word: 'delete', type: 'Type “delete” to confirm', go: 'Delete the account for good', cancel: 'Cancel',
    admin: 'An admin account can’t be deleted here. Give the admin role to someone else first.', failed: 'The account was not deleted. Try again a little later or write to us.',
  },
};

function DeleteAccount() {
  const { lang } = useLang();
  const t = DELETE[lang];
  const [open, setOpen] = useState(false);
  const [word, setWord] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const remove = async (e: FormEvent) => {
    e.preventDefault();
    setBusy(true);
    setError('');
    try {
      await backend.deleteAccount();
      // A fresh start: nothing of the account stays in the page's memory either.
      window.location.replace('/');
    } catch (err) {
      console.error('[account] delete failed', err);
      setError(err instanceof BackendError && err.code === 'not_allowed' ? t.admin : t.failed);
      setBusy(false);
    }
  };
  return (
    <Section Icon={Trash2} title={t.title} sub={t.sub}>
      {!open ? (
        <button type="button" onClick={() => setOpen(true)} className="min-h-11 font-semibold text-rose-700 underline underline-offset-4">
          {t.open}
        </button>
      ) : (
        <form onSubmit={remove}>
          <p className="font-medium text-ink">{t.what}</p>
          <ul className="mt-2 list-disc space-y-1 pl-5">
            {t.list.map((x) => (
              <li key={x}>{x}</li>
            ))}
          </ul>
          <p className="mt-3">{t.warn}</p>
          <label className="mt-4 block font-semibold text-ink">
            {t.type}
            <input value={word} onChange={(e) => setWord(e.target.value)} autoComplete="off" autoCapitalize="none" className={`${inputClass} mt-1.5 max-w-xs font-normal`} />
          </label>
          {error && (
            <p role="alert" className="mt-3 font-medium text-rose-700">
              {error}
            </p>
          )}
          <div className="mt-4 flex flex-wrap gap-2">
            <button type="submit" disabled={busy || word.trim().toLowerCase() !== t.word} className="btn-primary bg-coral-600! hover:bg-coral-700! disabled:bg-slate-200!">
              {busy && <Loader2 className="h-5 w-5 animate-spin" aria-hidden="true" />}
              {t.go}
            </button>
            <button type="button" onClick={() => setOpen(false)} className="btn-secondary">
              {t.cancel}
            </button>
          </div>
        </form>
      )}
    </Section>
  );
}

/** Digest / reminder email toggles. Each switch saves immediately. */
function NotificationSettings() {
  const { tx } = useAppText();
  const { profile, setProfile } = useAuth();
  const [busy, setBusy] = useState<string | null>(null);
  if (!profile) return null;

  const toggle = async (key: 'digest_opt_out' | 'reminders_opt_out') => {
    setBusy(key);
    try {
      setProfile(await backend.updateProfile({ [key]: !profile[key] }));
    } catch (err) {
      console.error('[profile] notification toggle failed', err);
      alert(tx.saveError);
    } finally {
      setBusy(null);
    }
  };

  const rows = [
    { key: 'digest_opt_out' as const, title: tx.profile.digest, sub: tx.profile.digestFree, available: true },
    { key: 'reminders_opt_out' as const, title: tx.profile.reminders, sub: tx.profile.remindersFree, available: true },
  ];

  return (
    <Section Icon={Bell} title={tx.profile.notifications}>
      <ul className="-mt-2 divide-y divide-slate-100">
        {rows.map(({ key, title, sub, available }) => {
          const on = available && !profile[key];
          return (
            <li key={key} className="flex items-center justify-between gap-4 py-3">
              <div>
                <p className="font-semibold text-slate-900">{title}</p>
                <p className="text-sm text-slate-500">{sub}</p>
              </div>
              <button
                type="button"
                role="switch"
                aria-checked={on}
                aria-label={title}
                disabled={!available || busy === key}
                onClick={() => toggle(key)}
                className={`relative h-7 w-12 shrink-0 rounded-full transition after:absolute after:-inset-2 disabled:cursor-not-allowed disabled:opacity-50 ${on ? 'bg-brand-600' : 'bg-slate-300'}`}
              >
                <span className={`absolute top-1 h-5 w-5 rounded-full bg-white shadow-sm transition-all ${on ? 'left-6' : 'left-1'}`} />
              </button>
            </li>
          );
        })}
      </ul>
    </Section>
  );
}

/** Email, account type and plan; site language; log out. */
function AccountSettings() {
  const { tx } = useAppText();
  const navigate = useNavigate();
  const { lang, setLang } = useLang();
  const { profile } = useAuth();
  if (!profile) return null;
  const planName = tx.profile.basic;

  const logout = async () => {
    await backend.signOut();
    navigate('/login', { replace: true });
  };

  const rows: [string, string][] = [
    [tx.profile.accountEmail, profile.email],
    [tx.profile.accountType, profile.account_type === 'student' ? tx.profile.accountStudent : tx.profile.accountRegular],
    [tx.profile.plan, planName],
  ];

  return (
    <Section Icon={UserRound} title={tx.profile.account}>
      <dl className="-mt-2 divide-y divide-slate-100">
        {rows.map(([label, value]) => (
          <div key={label} className="flex items-center justify-between gap-4 py-3">
            <dt className="text-sm text-slate-500">{label}</dt>
            <dd className="min-w-0 truncate text-right font-semibold text-slate-900">{value}</dd>
          </div>
        ))}
        <div className="flex items-center justify-between gap-4 py-3">
          <dt>
            <span className="flex items-center gap-1.5 text-sm text-slate-500">
              <Globe className="h-4 w-4" aria-hidden="true" />
              {tx.profile.language}
            </span>
            <span className="block text-xs text-slate-500">{tx.profile.languageSub}</span>
          </dt>
          <dd className="flex rounded-full border border-line p-0.5 text-xs font-bold">
            {(['az', 'en'] as const).map((l) => (
              <button
                key={l}
                type="button"
                onClick={() => setLang(l)}
                aria-pressed={lang === l}
                className={`min-h-9 rounded-full px-3.5 uppercase transition ${lang === l ? 'bg-brand-900 text-white' : 'text-slate-600'}`}
              >
                {l}
              </button>
            ))}
          </dd>
        </div>
        <div className="flex items-center justify-between gap-4 pt-3">
          <dt className="text-sm text-slate-500">{tx.profile.logoutSub}</dt>
          <dd>
            <button
              type="button"
              onClick={logout}
              className="inline-flex items-center gap-2 rounded-full border border-rose-200 px-4 py-2 text-sm font-bold text-rose-700 transition hover:bg-rose-50"
            >
              <LogOut className="h-4 w-4" aria-hidden="true" />
              {tx.profile.logout}
            </button>
          </dd>
        </div>
      </dl>
    </Section>
  );
}
