import { useEffect, useRef, useState, type ChangeEvent, type FormEvent, type ReactNode } from 'react';
import { Navigate, useSearchParams } from 'react-router-dom';
import { ArrowLeft, BookOpen, Briefcase, Cake, Camera, ChevronRight, FileText, GraduationCap, House, Link2, Loader2, Pencil, Plus, Settings, StickyNote, X, type LucideIcon } from 'lucide-react';
import { Link } from 'react-router-dom';
import { EUROPE, WorldMap } from '../../components/WorldMap';
import { around, mainBox, useWorld } from '../../lib/world';
import { useAuth } from '../AuthContext';
import { backend } from '../backend';
import { useData } from '../DataContext';
import { NotesBoard } from '../Notes';
import { Heading, LinkPanel, LinkRow } from '../panels';
import { badges, countryCode, visitedCountries } from '../personal';
import { completeness } from '../profileProgress';
import { StoryDialog } from '../story/StoryDialog';
import { COUNTRIES, INTERESTS, INTEREST_IDS, KINDS, type InterestId } from '../taxonomy';
import { useAppText } from '../text';
import type { LangLevel, Occupation, Profile, UserPrefs } from '../types';
import type { ProfilePatch } from '../backend/types';
import { Avatar, Chip, Field, Spinner, inputClass } from '../ui';
import { squareImage } from '../util';
import { ExperienceEditor, LanguagesEditor, PrefsTab, SkillsEditor, cleanPrefs } from './ProfileParts';
import { SettingsTab } from './ProfileSettings';

const OCCUPATIONS: Occupation[] = ['school', 'student', 'graduate', 'working', 'other'];
const LEVELS: LangLevel[] = ['A1', 'A2', 'B1', 'B2', 'C1', 'C2'];

const COPY = {
  az: {
    about: 'Haqqımda', aboutEmpty: 'Təhsilin, təcrübən və nə axtardığın. AI köməkçi də buna baxır.',
    interests: 'Maraqlarım', interestsEmpty: 'Hansı mövzular sənə maraqlıdır?',
    basics: 'Əsas məlumat', basicsEmpty: 'Oxuduğun və ya işlədiyin yer, ölkən, yaşın.',
    skills: 'Dillər və bacarıqlar', skillsEmpty: 'Bildiyin dillər və bacardıqların. CV-nə də düşür.',
    experience: 'Təcrübə', experienceEmpty: 'Keçmiş mübadilələr, könüllülük, layihələr.',
    wishes: 'Axtardığım proqramlar', wishesEmpty: 'Növ, müddət və ölkə seç, uyğun olanlar önə keçsin.',
    short: 'Qısa (5–21 gün)', long: 'Uzun (2–12 ay)', funded: 'Xərclər tam qarşılansın', passport: 'Pasportum var',
    edit: 'Dəyiş', add: 'Əlavə et', save: 'Yadda saxla', cancel: 'Ləğv et', back: 'Profil', next: 'Növbəti:',
    steps: { interests: 'maraqlarını seç', about: 'özün haqqında bir neçə cümlə yaz', languages: 'bildiyin dilləri əlavə et', basics: 'əsas məlumatını tamamla' },
    badges: 'Nailiyyətlərim', travels: (n: number) => (n ? `Səyahət xəritəm: ${n} ölkə` : 'Səyahət xəritəm'), share: 'Paylaş', noTravels: 'Qəbul olunduğun proqramların və təcrübəndəki ölkələrin rəngi burada dəyişəcək.',
    storyName: 'Gəzdiyim ölkələr', storyHead: 'ölkədə proqramda olmuşam', andMore: (n: number) => `və daha ${n}`, earned: 'qazanılıb', cv: 'CV-mi hazırla', cvSub: 'Bu məlumatlardan PDF', photo: 'Şəkli dəyiş', noPhoto: 'Şəkli sil',
  },
  en: {
    about: 'About me', aboutEmpty: 'Your studies, experience and what you are looking for. The AI helper reads it too.',
    interests: 'My interests', interestsEmpty: 'Which topics interest you?',
    basics: 'Basics', basicsEmpty: 'Where you study or work, your country, your age.',
    skills: 'Languages and skills', skillsEmpty: 'The languages you know and what you are good at. They go into your CV.',
    experience: 'Experience', experienceEmpty: 'Past exchanges, volunteering, projects.',
    wishes: 'What I am looking for', wishesEmpty: 'Choose types, length and countries to see those first.',
    short: 'Short (5–21 days)', long: 'Long (2–12 months)', funded: 'Fully funded only', passport: 'I have a passport',
    edit: 'Edit', add: 'Add', save: 'Save', cancel: 'Cancel', back: 'Profile', next: 'Next:',
    steps: { interests: 'pick your interests', about: 'write a few sentences about yourself', languages: 'add the languages you know', basics: 'complete the basics' },
    badges: 'My achievements', travels: (n: number) => (n ? `My travel map: ${n} countries` : 'My travel map'), share: 'Share', noTravels: 'Countries of the programmes you were accepted to, and of your experience, will change colour here.',
    storyName: 'Countries I have been to', storyHead: 'countries I joined a programme in', andMore: (n: number) => `and ${n} more`, earned: 'earned', cv: 'Make my CV', cvSub: 'A PDF from this profile', photo: 'Change photo', noPhoto: 'Remove photo',
  },
};
type Part = 'about' | 'interests' | 'basics' | 'skills' | 'experience';

/** /app/profile: the person at a glance; each part has its own small form. Notes, wishes and settings are pages of their own (?tab=). */
export default function ProfilePage() {
  const { tx, lang } = useAppText();
  const t = COPY[lang];
  const { profile } = useAuth();
  const [params] = useSearchParams();
  const tab = params.get('tab');
  if (!profile) return <Spinner label={tx.loading} />;

  if (tab === 'notes' || tab === 'match' || tab === 'settings') {
    return (
      <div className="mx-auto max-w-2xl">
        <Link to="/app/profile" className="inline-flex min-h-10 items-center gap-1.5 text-sm font-semibold text-slate-600 hover:text-brand-700">
          <ArrowLeft className="h-4 w-4" aria-hidden="true" />
          {t.back}
        </Link>
        <h1 className="page-title mt-1">{tab === 'notes' ? tx.notes.title : tab === 'match' ? t.wishes : tx.account.settings}</h1>
        {tab === 'notes' ? <NotesBoard /> : tab === 'match' ? <PrefsTab /> : <SettingsTab />}
      </div>
    );
  }
  // Old links to parts that are now on the page itself.
  if (tab) return <Navigate to="/app/profile" replace />;
  return <Overview profile={profile} />;
}

function Overview({ profile: p }: { profile: Profile }) {
  const { tx, lang } = useAppText();
  const t = COPY[lang];
  const { opportunities, saved } = useData();
  const [editing, setEditing] = useState<Part | null>(null);
  const [story, setStory] = useState(false);
  const prefs = p.prefs ?? {};
  const items = [...saved.values()];
  const countries = visitedCountries(prefs, (opportunities ?? []).filter((o) => saved.get(o.id)?.status === 'accepted'));
  const { percent, missing } = completeness(p);
  const step: Part | null = missing.includes('interests') ? 'interests' : missing.includes('about') ? 'about' : missing.includes('languages') ? 'skills' : missing.some((m) => m !== 'photo') ? 'basics' : null;
  const facts: [LucideIcon, string][] = [
    ...(prefs.occupation ? [[Briefcase, tx.profile.occupations[prefs.occupation]] as [LucideIcon, string]] : []),
    ...(prefs.school ? [[GraduationCap, prefs.school] as [LucideIcon, string]] : []),
    ...(prefs.field ? [[BookOpen, prefs.field] as [LucideIcon, string]] : []),
    ...(p.country ? [[House, p.country] as [LucideIcon, string]] : []),
    ...(prefs.birth_year ? [[Cake, String(prefs.birth_year)] as [LucideIcon, string]] : []),
    ...(prefs.linkedin ? [[Link2, prefs.linkedin.replace(/^https?:\/\/(www\.)?/, '')] as [LucideIcon, string]] : []),
  ];
  const wishes = [
    ...(prefs.kinds ?? []).map((k) => KINDS[k][lang]), ...(prefs.duration === 'short' ? [t.short] : []), ...(prefs.duration === 'long' ? [t.long] : []),
    ...(prefs.funded_only ? [t.funded] : []), ...(prefs.passport ? [t.passport] : []), ...(prefs.destinations ?? []),
  ];
  const languages = prefs.languages ?? [];
  const skills = prefs.skills ?? [];
  const list = badges(p, items, countries);

  return (
    <div>
      <Top profile={p} percent={percent} numbers={[[items.filter((i) => i.status === 'saved').length, tx.dash.saved], [items.filter((i) => i.status !== 'saved').length, tx.journey.total], [items.filter((i) => i.status === 'accepted').length, tx.journey.accepted]]} />

      {step && (
        <button type="button" onClick={() => setEditing(step)} className="card mb-4 flex w-full items-center gap-3 px-4 py-3 text-left transition-colors hover:bg-slate-50">
          <span className="flex-1">
            <span className="block text-sm text-slate-600">{tx.profile.completeness(percent)}</span>
            <span className="block font-semibold text-ink">
              {t.next} {step === 'skills' ? t.steps.languages : t.steps[step as 'interests' | 'about' | 'basics']}
            </span>
          </span>
          <ChevronRight className="h-5 w-5 text-brand-600" aria-hidden="true" />
        </button>
      )}

      <div className="grid items-start gap-4 lg:grid-cols-2">
        <div className="space-y-4">
          <Card title={t.about} empty={t.aboutEmpty} onEdit={() => setEditing('about')}>
            {p.about && <p className="whitespace-pre-line leading-relaxed text-ink wrap-break-word">{p.about}</p>}
          </Card>
          <Card title={t.interests} empty={t.interestsEmpty} onEdit={() => setEditing('interests')}>
            {p.interests.length > 0 && <Tags names={p.interests.map((i) => INTERESTS[i as InterestId]?.[lang] ?? i)} />}
          </Card>
          <Card title={t.wishes} empty={t.wishesEmpty} to="/app/profile?tab=match">
            {wishes.length > 0 && <Tags names={wishes} />}
          </Card>
        </div>
        <div className="space-y-4">
          <Card title={t.basics} empty={t.basicsEmpty} onEdit={() => setEditing('basics')}>
            {facts.length > 0 && (
              <ul className="space-y-2.5">
                {facts.map(([Icon, text]) => (
                  <li key={text} className="flex gap-3 text-ink">
                    <Icon className="mt-0.5 h-5 w-5 shrink-0 text-slate-500" aria-hidden="true" />
                    <span className="min-w-0 wrap-anywhere">{text}</span>
                  </li>
                ))}
              </ul>
            )}
          </Card>
          <Card title={t.skills} empty={t.skillsEmpty} onEdit={() => setEditing('skills')}>
            {(languages.length > 0 || skills.length > 0) && (
              <>
                <ul className="space-y-2">
                  {languages.map((l) => {
                    const at = l.level === 'native' ? LEVELS.length : LEVELS.indexOf(l.level) + 1;
                    return (
                      <li key={l.name} className="flex items-center gap-3 text-ink">
                        <span className="flex-1">{l.name}</span>
                        <span className="flex gap-1" aria-hidden="true">
                          {LEVELS.map((x, i) => (
                            <span key={x} className={`h-1.5 w-3.5 rounded-full ${i < at ? 'bg-brand-600' : 'bg-slate-200'}`} />
                          ))}
                        </span>
                        <span className="w-16 text-right text-sm font-semibold">{l.level === 'native' ? tx.profile.levelNative : l.level}</span>
                      </li>
                    );
                  })}
                </ul>
                {skills.length > 0 && <div className={languages.length ? 'mt-3.5' : ''}><Tags names={skills} /></div>}
              </>
            )}
          </Card>
          <Card title={t.experience} empty={t.experienceEmpty} onEdit={() => setEditing('experience')}>
            {(prefs.experiences?.length ?? 0) > 0 && (
              <ol>
                {prefs.experiences!.map((e, i, all) => (
                  <li key={i} className="relative pb-4 pl-6 last:pb-0">
                    <span aria-hidden="true" className="absolute left-0 top-1.5 h-2.5 w-2.5 rounded-full bg-brand-600" />
                    {i < all.length - 1 && <span aria-hidden="true" className="absolute bottom-0 left-1 top-5 border-l-2 border-line" />}
                    <span className="block font-medium text-ink">{e.title}</span>
                    <span className="block text-sm text-slate-600">{[e.org, e.country, e.year].filter(Boolean).join(', ')}</span>
                  </li>
                ))}
              </ol>
            )}
          </Card>
        </div>
      </div>

      <section className="mt-8" aria-labelledby="badges-title">
        <Heading id="badges-title" title={t.badges} />
        <ul className="chip-row gap-3! lg:grid! lg:grid-cols-8">
          {[...list.filter((b) => b.earned), ...list.filter((b) => !b.earned)].map((b) => (
            <li key={b.id} title={tx.journey.badges[b.id].how} className="card flex w-29 shrink-0 flex-col items-center px-2 py-3.5 text-center lg:w-auto">
              <span aria-hidden="true" className={`text-3xl leading-none ${b.earned ? '' : 'opacity-30'}`}>
                {b.emoji}
              </span>
              <span className={`mt-2.5 text-sm font-medium leading-tight ${b.earned ? 'text-ink' : 'text-slate-600'}`}>{tx.journey.badges[b.id].name}</span>
              <span className="sr-only">{b.earned ? t.earned : tx.journey.badges[b.id].how}</span>
            </li>
          ))}
        </ul>
      </section>

      <div className="mt-8 grid items-start gap-4 lg:grid-cols-2">
        <section aria-labelledby="travels-title">
          <div className="flex items-center justify-between gap-4">
            <Heading id="travels-title" title={t.travels(countries.length)} />
            {countries.length > 0 && (
              <button type="button" onClick={() => setStory(true)} className="mb-2.5 min-h-9 text-sm font-semibold text-brand-700 hover:underline">
                {t.share}
              </button>
            )}
          </div>
          <Travels countries={countries} empty={t.noTravels} />
        </section>
        <div className="lg:mt-11.5">
          <LinkPanel>
            <LinkRow to="/app/cv" Icon={FileText} title={t.cv} sub={t.cvSub} />
            <LinkRow to="/app/profile?tab=notes" Icon={StickyNote} title={tx.notes.title} />
            <LinkRow to="/app/profile?tab=settings" Icon={Settings} title={tx.account.settings} />
          </LinkPanel>
        </div>
      </div>

      {editing && <Editor key={editing} part={editing} profile={p} onClose={() => setEditing(null)} />}
      {story && (
        <StoryDialog
          onClose={() => setStory(false)}
          stories={[{ id: 'travels', name: t.storyName, big: String(countries.length), headline: t.storyHead, facts: [...countries.slice(0, 5), ...(countries.length > 5 ? [t.andMore(countries.length - 5)] : [])], countries, link: window.location.origin }]}
        />
      )}
    </div>
  );
}

/** Photo, name and numbers on the blue band. */
function Top({ profile: p, percent, numbers }: { profile: Profile; percent: number; numbers: [number, string][] }) {
  const { tx, lang } = useAppText();
  const t = COPY[lang];
  const { setProfile } = useAuth();
  const file = useRef<HTMLInputElement>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState(false);
  const change = async (image: Promise<Blob> | null) => {
    setBusy(true);
    setError(false);
    try {
      setProfile(await backend.setAvatar(image && (await image)));
    } catch (err) {
      console.error('[profile] photo failed', err);
      setError(true);
    } finally {
      setBusy(false);
    }
  };
  const pick = (e: ChangeEvent<HTMLInputElement>) => {
    const chosen = e.target.files?.[0];
    e.target.value = ''; // the same file can be picked again
    if (chosen) void change(squareImage(chosen));
  };
  const line = p.headline || [p.prefs?.occupation ? tx.profile.occupations[p.prefs.occupation] : '', p.prefs?.school].filter(Boolean).join(', ');
  const round = 2 * Math.PI * 47;
  return (
    <header data-band className="page-band flex flex-col items-center gap-4 text-center sm:flex-row sm:gap-6 sm:text-left">
      <div className="relative shrink-0">
        {/* The ring shows how much of the profile is ready. */}
        <svg viewBox="0 0 100 100" role="img" aria-label={tx.profile.completeness(percent)} className="h-28 w-28 -rotate-90">
          <circle cx="50" cy="50" r="47" fill="none" stroke="#fff" strokeOpacity="0.2" strokeWidth="3.5" />
          <circle cx="50" cy="50" r="47" fill="none" stroke="#ffb700" strokeWidth="3.5" strokeLinecap="round" strokeDasharray={round} strokeDashoffset={round * (1 - percent / 100)} />
        </svg>
        <Avatar profile={p} className="absolute inset-2.5 h-23! w-23! text-3xl" />
        <button type="button" onClick={() => file.current?.click()} disabled={busy} aria-label={t.photo} title={t.photo} className="absolute -bottom-1 -right-1 flex h-10 w-10 items-center justify-center rounded-full border-2 border-(--band) bg-[#fff] text-[#003b95]">
          {busy ? <Loader2 className="h-4 w-4 animate-spin" aria-hidden="true" /> : <Camera className="h-4 w-4" aria-hidden="true" />}
        </button>
        <input ref={file} type="file" accept="image/jpeg,image/png,image/webp" onChange={pick} className="hidden" />
      </div>
      <div className="min-w-0 max-w-full flex-1">
        <h1 className="text-2xl font-bold leading-tight text-[#fff] wrap-break-word sm:text-3xl">{p.full_name || p.email}</h1>
        {line && <p className="mt-1 text-[#fff]/90">{line}</p>}
        {p.avatar_url && (
          <button type="button" onClick={() => void change(null)} disabled={busy} className="mt-1 min-h-9 text-sm text-[#fff]/80 underline underline-offset-4 hover:text-[#fff]">
            {t.noPhoto}
          </button>
        )}
        {error && (
          <p role="alert" className="mt-1 text-sm font-medium text-sun">
            {tx.profile.photoError}
          </p>
        )}
      </div>
      <dl className="flex gap-8 sm:gap-9">
        {numbers.map(([n, label]) => (
          <div key={label} className="flex flex-col-reverse text-center">
            <dt className="text-sm text-[#fff]/85">{label}</dt>
            <dd className="text-2xl font-bold tabular-nums">{n}</dd>
          </div>
        ))}
      </dl>
    </header>
  );
}

function Tags({ names }: { names: string[] }) {
  return (
    <ul className="flex flex-wrap gap-2">
      {names.map((n) => (
        <li key={n} className="rounded-lg bg-brand-50 px-2.5 py-1 text-sm font-medium text-brand-800">
          {n}
        </li>
      ))}
    </ul>
  );
}

/** One part of the profile. An empty one says what belongs there. */
function Card({ title, empty, onEdit, to, children }: { title: string; empty: string; onEdit?: () => void; to?: string; children: ReactNode }) {
  const { lang } = useAppText();
  const t = COPY[lang];
  const label = `${title}: ${children ? t.edit : t.add}`;
  const icon = children ? <Pencil className="h-5 w-5" aria-hidden="true" /> : <Plus className="h-5 w-5" aria-hidden="true" />;
  const cls = '-mr-2 -mt-2 flex h-11 w-11 shrink-0 items-center justify-center rounded-full text-brand-600 transition-colors hover:bg-brand-50';
  return (
    <section className="card p-4 sm:p-5">
      <div className="flex items-start justify-between gap-3">
        <h2 className="text-base font-semibold">{title}</h2>
        {to ? (
          <Link to={to} aria-label={label} title={label} className={cls}>
            {icon}
          </Link>
        ) : (
          <button type="button" onClick={onEdit} aria-label={label} title={label} className={cls}>
            {icon}
          </button>
        )}
      </div>
      {children || <p className="pr-8 text-slate-600">{empty}</p>}
    </section>
  );
}

function Travels({ countries, empty }: { countries: string[]; empty: string }) {
  const world = useWorld();
  const known = countries.map(countryCode).filter((c) => world?.[c]);
  // Europe, or wider when someone has been further.
  const far = known.some((c) => {
    const [w, s, e, n] = mainBox(world![c]);
    return w < EUROPE[0] - 4 || s < EUROPE[1] - 8 || e > EUROPE[2] + 40 || n > EUROPE[3] + 12;
  });
  return (
    <div className="card overflow-hidden">
      <WorldMap
        label={countries.join(', ') || empty}
        w={480}
        h={220}
        box={far ? around([EUROPE, ...known.map((c) => mainBox(world![c]))]) : EUROPE}
        marks={{ AZ: '#ffb700', ...Object.fromEntries(known.map((c) => [c, 'var(--color-brand-600)'])) }}
      />
      <p className={`px-4 py-3 ${countries.length ? 'text-ink' : 'text-slate-600'}`}>{countries.join(', ') || empty}</p>
    </div>
  );
}

/** The form of one part, over the page. Closing it without saving changes nothing. */
function Editor({ part, profile, onClose }: { part: Part; profile: Profile; onClose: () => void }) {
  const { tx, lang } = useAppText();
  const t = COPY[lang];
  const { setProfile } = useAuth();
  const dialog = useRef<HTMLDialogElement>(null);
  const [form, setForm] = useState<ProfilePatch>({ full_name: profile.full_name, headline: profile.headline, country: profile.country, about: profile.about, interests: profile.interests });
  const [prefs, setPrefs] = useState<UserPrefs>(profile.prefs ?? {});
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const patch = (x: ProfilePatch) => setForm((cur) => ({ ...cur, ...x }));
  const patchPrefs = (x: Partial<UserPrefs>) => setPrefs((cur) => ({ ...cur, ...x }));
  useEffect(() => {
    if (!dialog.current?.open) dialog.current?.showModal();
  }, []);

  const save = async (e: FormEvent) => {
    e.preventDefault();
    if (part === 'basics' && !form.full_name?.trim()) return setError(tx.auth.errors.nameRequired);
    setBusy(true);
    setError('');
    // Only what this form shows is sent.
    const own: Record<Part, ProfilePatch> = {
      about: { about: form.about?.trim() },
      interests: { interests: form.interests },
      basics: { full_name: form.full_name?.trim(), headline: form.headline?.trim(), country: form.country, prefs: cleanPrefs(prefs) },
      skills: { prefs: cleanPrefs(prefs) },
      experience: { prefs: cleanPrefs(prefs) },
    };
    try {
      setProfile(await backend.updateProfile(own[part]));
      dialog.current?.close();
    } catch (err) {
      console.error('[profile] save failed', err);
      setError(tx.saveError);
      setBusy(false);
    }
  };
  const interests = form.interests ?? [];
  const about = form.about ?? '';
  const year = new Date().getFullYear();

  return (
    <dialog
      ref={dialog}
      aria-labelledby="editor-title"
      onClose={onClose}
      onClick={(e) => e.target === e.currentTarget && dialog.current?.close()}
      className="m-0 mx-auto mt-auto max-h-[92dvh] w-full max-w-xl animate-[sheet-up_0.2s_ease-out] rounded-t-2xl bg-paper p-0 text-slate-700 backdrop:bg-[#1a1a1a]/50 sm:m-auto sm:rounded-2xl"
    >
      <form onSubmit={save} className="flex max-h-[92dvh] flex-col">
        <header className="flex shrink-0 items-center justify-between border-b border-line bg-white py-1.5 pl-4 pr-1.5 sm:pl-5">
          <h2 id="editor-title" className="text-lg font-bold">
            {t[part]}
          </h2>
          <button type="button" onClick={() => dialog.current?.close()} aria-label={t.cancel} className="flex h-11 w-11 items-center justify-center rounded-full hover:bg-slate-100">
            <X className="h-5 w-5" aria-hidden="true" />
          </button>
        </header>
        <div className="min-h-0 flex-1 space-y-4 overflow-y-auto p-4 sm:p-5">
          {part === 'about' && (
            <>
              <textarea aria-label={t.about} rows={8} maxLength={2000} value={about} onChange={(e) => patch({ about: e.target.value })} placeholder={tx.profile.aboutPh} className={`${inputClass} resize-y`} />
              <p className="text-sm text-slate-600">{tx.profile.aboutCount(about.length)}</p>
              <ul className="flex flex-wrap gap-2">
                {tx.profile.aboutTips.map((tip) => (
                  <li key={tip.label}>
                    <Chip on={false} onClick={() => patch({ about: `${about.trim() ? `${about.trimEnd()}\n` : ''}${tip.text}`.slice(0, 2000) })}>
                      <Plus className="h-4 w-4" aria-hidden="true" />
                      {tip.label}
                    </Chip>
                  </li>
                ))}
              </ul>
            </>
          )}
          {part === 'interests' && (
            <div className="flex flex-wrap gap-2">
              {INTEREST_IDS.map((id) => (
                <Chip key={id} on={interests.includes(id)} onClick={() => patch({ interests: interests.includes(id) ? interests.filter((x) => x !== id) : [...interests, id] })}>
                  {INTERESTS[id][lang]}
                </Chip>
              ))}
            </div>
          )}
          {part === 'basics' && (
            <>
              <Field label={tx.profile.name} htmlFor="p-name">
                <input id="p-name" value={form.full_name} maxLength={80} autoComplete="name" onChange={(e) => patch({ full_name: e.target.value })} className={inputClass} />
              </Field>
              <Field label={tx.profile.headline} htmlFor="p-headline">
                <input id="p-headline" value={form.headline} maxLength={80} onChange={(e) => patch({ headline: e.target.value })} placeholder={tx.profile.headlinePh} className={inputClass} />
              </Field>
              <Field label={tx.profile.occupation}>
                <div className="flex flex-wrap gap-2">
                  {OCCUPATIONS.map((o) => (
                    <Chip key={o} on={prefs.occupation === o} onClick={() => patchPrefs({ occupation: prefs.occupation === o ? undefined : o })}>
                      {tx.profile.occupations[o]}
                    </Chip>
                  ))}
                </div>
              </Field>
              <Field label={tx.profile.school} htmlFor="p-school">
                <input id="p-school" value={prefs.school ?? ''} maxLength={100} onChange={(e) => patchPrefs({ school: e.target.value })} placeholder={tx.profile.schoolPh} className={inputClass} />
              </Field>
              <Field label={tx.profile.field} htmlFor="p-field">
                <input id="p-field" value={prefs.field ?? ''} maxLength={100} onChange={(e) => patchPrefs({ field: e.target.value })} placeholder={tx.profile.fieldPh} className={inputClass} />
              </Field>
              <div className="grid gap-4 sm:grid-cols-2">
                <Field label={tx.profile.country} htmlFor="p-country">
                  <select id="p-country" value={form.country} onChange={(e) => patch({ country: e.target.value })} className={inputClass}>
                    <option value="">{tx.profile.countryPh}</option>
                    {COUNTRIES.map((c) => (
                      <option key={c}>{c}</option>
                    ))}
                  </select>
                </Field>
                <Field label={tx.profile.birthYear} htmlFor="p-birth" hint={tx.profile.birthYearHint}>
                  <select id="p-birth" value={prefs.birth_year ?? ''} onChange={(e) => patchPrefs({ birth_year: Number(e.target.value) || undefined })} className={inputClass}>
                    <option value="">{tx.profile.birthYearPh}</option>
                    {Array.from({ length: 50 }, (_, k) => year - 12 - k).map((y) => (
                      <option key={y}>{y}</option>
                    ))}
                  </select>
                </Field>
              </div>
              <Field label={tx.profile.linkedin} htmlFor="p-linkedin">
                <input id="p-linkedin" type="url" value={prefs.linkedin ?? ''} maxLength={200} onChange={(e) => patchPrefs({ linkedin: e.target.value })} placeholder="https://linkedin.com/in/…" className={inputClass} />
              </Field>
            </>
          )}
          {part === 'skills' && (
            <>
              <Field label={tx.profile.sectionLanguages}>
                <LanguagesEditor value={prefs.languages ?? []} onChange={(languages) => patchPrefs({ languages })} />
              </Field>
              <Field label={tx.profile.sectionSkills}>
                <SkillsEditor value={prefs.skills ?? []} onChange={(skills) => patchPrefs({ skills })} />
              </Field>
            </>
          )}
          {part === 'experience' && <ExperienceEditor value={prefs.experiences ?? []} onChange={(experiences) => patchPrefs({ experiences })} />}
        </div>
        <footer className="shrink-0 border-t border-line bg-white p-4 pb-[calc(1rem+env(safe-area-inset-bottom))] sm:px-5">
          {error && (
            <p role="alert" className="mb-2 font-medium text-rose-700">
              {error}
            </p>
          )}
          <button type="submit" disabled={busy} className="btn-primary min-h-12 w-full">
            {busy && <Loader2 className="h-5 w-5 animate-spin" aria-hidden="true" />}
            {t.save}
          </button>
        </footer>
      </form>
    </dialog>
  );
}
