import { BookOpen, CalendarDays, ChevronRight, CircleHelp, Code2, FileText, GraduationCap, HeartHandshake, LogOut, Map as MapIcon, PenLine, Settings, Shield, StickyNote, UserRound, UsersRound } from 'lucide-react';
import { Link, useNavigate } from 'react-router-dom';
import { DisplaySettings } from '../../components/SiteMenu';
import { useLang } from '../../i18n';
import { useAuth } from '../AuthContext';
import { backend } from '../backend';
import { communityText } from '../community/text';
import { Heading, LinkPanel, LinkRow } from '../panels';
import { completeness } from '../profileProgress';
import { QUIZ_COPY } from '../quiz';
import { useAppText } from '../text';
import { Avatar } from '../ui';

const COPY = {
  az: { title: 'Menyu', guides: 'Bələdçilər və proqramlar', signIn: 'Hesabına daxil ol', signInSub: 'Siyahın, qeydlərin və CV-n hər cihazda səninlə olsun', look: 'Görünüş' },
  en: { title: 'Menu', guides: 'Guides and programmes', signIn: 'Sign in', signInSub: 'Your list, notes and CV on every device', look: 'Appearance' },
};

/** /app/menu: everything that isn't a tab of its own, the same as in the Android app. */
export default function MenuPage() {
  const { tx } = useAppText();
  const { lang } = useLang();
  const { profile, userId } = useAuth();
  const navigate = useNavigate();
  const t = COPY[lang];
  const logout = async () => {
    await backend.signOut();
    navigate('/login', { replace: true });
  };

  return (
    <div className="mx-auto max-w-2xl">
      <h1 className="page-title">{t.title}</h1>
      <Link to={userId ? '/app/profile' : '/login'} state={userId ? undefined : { from: '/app/menu' }} className="card mt-4 flex items-center gap-4 p-4 transition-colors hover:bg-slate-50">
        {userId ? (
          <Avatar profile={profile} className="h-14 w-14 text-lg" />
        ) : (
          <span className="flex h-14 w-14 shrink-0 items-center justify-center rounded-full bg-brand-100 text-brand-800">
            <UserRound className="h-7 w-7" aria-hidden="true" />
          </span>
        )}
        <span className="min-w-0 flex-1">
          <span className="block truncate font-semibold text-ink">{userId ? profile?.full_name || profile?.email : t.signIn}</span>
          <span className="block text-sm text-slate-600">{profile ? tx.profile.completeness(completeness(profile).percent) : t.signInSub}</span>
        </span>
        <ChevronRight className="h-5 w-5 shrink-0 text-slate-500" aria-hidden="true" />
      </Link>

      <div className="mt-6">
        <Heading title={tx.navGroups.explore} />
        <LinkPanel>
          <LinkRow to="/programs" Icon={HeartHandshake} title={tx.local.short} />
          <LinkRow to="/app/map" Icon={MapIcon} title={tx.nav.map} />
          <LinkRow to="/app/calendar" Icon={CalendarDays} title={tx.nav.calendar} />
          <LinkRow to="/guides" Icon={BookOpen} title={t.guides} />
          <LinkRow to="/test" Icon={CircleHelp} title={QUIZ_COPY[lang].title} />
          <LinkRow to="/app/community" Icon={UsersRound} title={communityText[lang].title} />
        </LinkPanel>
      </div>

      <div className="mt-8">
        <Heading title={tx.navGroups.mine} />
        <LinkPanel>
          <LinkRow to="/app/ai" Icon={PenLine} title={tx.account.letters} />
          <LinkRow to="/app/cv" Icon={FileText} title={tx.account.cv} />
          <LinkRow to="/app/profile?tab=notes" Icon={StickyNote} title={tx.notes.title} />
          <LinkRow to="/app/profile?tab=settings" Icon={Settings} title={tx.account.settings} />
        </LinkPanel>
      </div>

      {profile?.is_admin && (
        <div className="mt-8">
          <Heading title={tx.nav.admin} />
          <LinkPanel>
            <LinkRow to="/admin" Icon={Shield} title={tx.nav.admin} />
            <LinkRow to="/student" Icon={GraduationCap} title={tx.nav.student} />
            <LinkRow to="/app/hackathons" Icon={Code2} title="Hackathons" />
          </LinkPanel>
        </div>
      )}

      <div className="mt-8">
        <Heading title={t.look} />
        <div className="card py-2 [&>div]:border-t-0 [&>div]:pt-0">
          <DisplaySettings />
        </div>
      </div>
      {userId && (
        <div className="mt-6">
          <LinkPanel>
            <LinkRow onClick={logout} Icon={LogOut} title={tx.nav.logout} sub={profile?.email} />
          </LinkPanel>
        </div>
      )}
    </div>
  );
}
