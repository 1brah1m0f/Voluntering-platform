import { type ReactNode } from 'react';
import { Link, NavLink, Navigate, Outlet, useLocation, useNavigate, useParams } from 'react-router-dom';
import { BookOpen, Bookmark, Code2, Compass, FileText, GraduationCap, House, ListChecks, LogOut, Map as MapIcon, PenLine, Search, Settings, Shield, UserRound, UsersRound, type LucideIcon } from 'lucide-react';
import { BRAND } from '../config';
import { Logo } from '../components/Icons';
import Navbar from '../components/Navbar';
import { DisplaySettings, SiteMenu, menuItemClass } from '../components/SiteMenu';
import { useLang } from '../i18n';
import { backend } from './backend';
import { useAuth } from './AuthContext';
import { hackathonText } from './hackathons/text';
import { DataProvider } from './DataContext';
import { useAppText } from './text';
import { Avatar, Spinner } from './ui';
import { communityText } from './community/text';
import { homeFor, isRegularOnly, isStudentOnly } from './plans';

/** Durable activation messages are shared by the regular and student shells. */
/** The landing page is for guests; signed-in users go straight to their own home. */
export function LandingRoute({ children }: { children: ReactNode }) {
  const { loading, userId, profile } = useAuth();
  if (loading) return <Spinner />;
  if (userId) return <Navigate to={homeFor(profile)} replace />;
  return <>{children}</>;
}

/** Renders children only for signed-in users; otherwise redirects to /login. */
export function RequireAuth() {
  const { loading, userId } = useAuth();
  const location = useLocation();
  if (loading) return <Spinner />;
  // Keep the query/hash so an OAuth error from Supabase reaches the login page.
  if (!userId) return <Navigate to={`/login${location.search}${location.hash}`} replace state={{ from: location.pathname }} />;
  return <Outlet />;
}

export function RequireAdmin() {
  const { profile } = useAuth();
  if (!profile) return <Spinner />;
  if (!profile.is_admin) return <Navigate to="/app" replace />;
  return <Outlet />;
}

/** The student section: student accounts (and admins). Regular accounts go back to their dashboard. */
export function RequireStudentAuth() {
  const { loading, userId, profile } = useAuth();
  if (loading) return <Spinner />;
  if (!userId) return <Navigate to="/login" replace />;
  if (isRegularOnly(profile)) return <Navigate to="/app/home" replace />;
  return <Outlet />;
}

/** Shell of the student section (/student, /student/profile): a top bar with the account menu. */
export function StudentLayout() {
  const { tx } = useAppText();
  const { lang } = useLang();
  const { profile } = useAuth();
  const navigate = useNavigate();
  const logout = async () => {
    await backend.signOut();
    navigate('/login', { replace: true });
  };
  return (
    <div className="app-surface min-h-screen">
      {backend.mode === 'demo' && <p className="border-b border-amber-200 bg-amber-50 px-4 py-2 text-center text-sm text-amber-900">{tx.demoBanner}</p>}
      <header className="sticky top-0 z-40 top-bar print:hidden">
        <div className="container-x flex h-16 items-center gap-2">
          <Link to="/student" className="flex items-center gap-2 text-xl font-bold tracking-tight text-ink">
            <Logo className="h-8 w-8" />
            {BRAND}
          </Link>
          <nav aria-label="App" className="ml-2 hidden items-center gap-1 sm:flex">
            <TopLink to="/student" end label={tx.student.hubTitle} />
            <TopLink to="/student/community" label={communityText[lang].title} />
          </nav>
          <div className="ml-auto">
            <SiteMenu label={tx.account.menu} button={<Avatar profile={profile} />}>
              <ul className="pb-2">
                <li><Link to="/student/profile" className={menuItemClass}><UserRound className="h-5 w-5 text-slate-500" aria-hidden="true" />{tx.nav.profile}</Link></li>
                <li className="sm:hidden"><Link to="/student/community" className={menuItemClass}><UsersRound className="h-5 w-5 text-slate-500" aria-hidden="true" />{communityText[lang].title}</Link></li>
                {/* Admins also use the regular app; students only have this section. */}
                {profile?.is_admin && <li><Link to="/app/home" className={menuItemClass}><Shield className="h-5 w-5 text-slate-500" aria-hidden="true" />{tx.nav.admin}</Link></li>}
              </ul>
              <DisplaySettings />
              <button type="button" onClick={logout} className={`${menuItemClass} mt-2`}><LogOut className="h-5 w-5 text-slate-500" aria-hidden="true" />{tx.nav.logout}</button>
            </SiteMenu>
          </div>
        </div>
      </header>
      <main className="container-x py-5 sm:py-8">
        <Outlet />
      </main>
    </div>
  );
}

function TopLink({ to, end = false, label, active }: { to: string; end?: boolean; label: string; active?: boolean }) {
  return (
    <NavLink
      to={to}
      end={end}
      className={({ isActive }) =>
        `flex h-10 items-center rounded-full px-3.5 text-[0.9375rem] font-medium transition-colors ${(active ?? isActive) ? 'nav-on bg-[rgb(20_37_43/0.07)] text-ink' : 'text-slate-600 hover:text-ink'}`
      }
    >
      {label}
    </NavLink>
  );
}

/** /app/o/:id moved to /o/:id; keeps links in already-sent emails working. */
export function OldDetailRedirect() {
  const { id = '' } = useParams();
  return <Navigate to={`/o/${id}`} replace />;
}

/**
 * App shell: one top bar on every screen, plus a tab bar on phones for members.
 * Guests keep the landing page's bar, so moving between the two doesn't feel like another site.
 */
export default function AppLayout() {
  const { tx } = useAppText();
  const { lang } = useLang();
  const { loading, userId, profile } = useAuth();
  const navigate = useNavigate();
  const location = useLocation();
  const guest = !userId;
  // After signing in, come back to the page the guest was looking at.
  const back = { from: location.pathname + location.search };

  const discovery = profile?.is_admin ? profile.prefs?.discovery_mode : undefined;
  const hackOnly = discovery === 'hackathons';
  const ht = hackathonText[lang];
  const community = communityText[lang].title;

  if (loading) return <Spinner />;
  // Student accounts don't see the regular app, its public pages included.
  if (isStudentOnly(profile)) return <Navigate to="/student" replace />;
  if (profile?.is_admin && ['/app', '/app/home'].includes(location.pathname)) {
    if (!discovery) return <Navigate to="/app/discover" replace />;
    if (hackOnly) return <Navigate to="/app/hackathons" replace />;
  }

  type NavItem = { to: string; end?: boolean; label: string; Icon: LucideIcon; active?: boolean };
  const path = location.pathname;
  const savedHackathons = new URLSearchParams(location.search).get('saved') === '1';
  const hackathons: NavItem = { to: '/app/hackathons', label: ht.title, Icon: Code2, active: path.startsWith('/app/hackathons') && !savedHackathons };
  const home: NavItem = { to: '/app/home', label: tx.nav.home, Icon: House };
  // The list, map and calendar are views of one page; an opportunity belongs to it too.
  const browse: NavItem = { to: '/app', end: true, label: tx.nav.opportunities, Icon: Search, active: ['/app', '/app/calendar'].includes(path) || path.startsWith('/o/') };
  const map: NavItem = { to: '/app/map', label: tx.nav.map, Icon: MapIcon };
  const tracker: NavItem = { to: '/app/tracker', label: tx.nav.tracker, Icon: ListChecks };
  const guides: NavItem = { to: '/guides', label: tx.nav.guides, Icon: BookOpen, active: path.startsWith('/guides') || path.startsWith('/programs/') };
  const main: NavItem[] = hackOnly
    ? [hackathons, { to: '/app/hackathons?saved=1', label: ht.savedOnly, Icon: Bookmark, active: path.startsWith('/app/hackathons') && savedHackathons }]
    : [home, browse, map, ...(discovery === 'both' ? [hackathons] : []), tracker, guides];
  // Phones: the pages used every time. The rest is in the account menu.
  const profileTab: NavItem = { to: '/app/profile', label: tx.nav.profile, Icon: UserRound };
  const tabs: NavItem[] = hackOnly ? [...main, profileTab] : [home, browse, map, tracker, profileTab];
  const onboarding = path === '/app/welcome';
  const showTabs = !guest && !onboarding;

  const logout = async () => {
    await backend.signOut();
    navigate('/login', { replace: true });
  };

  const account: { to: string; label: string; Icon: LucideIcon; phoneOnly?: boolean }[] = [
    { to: '/app/profile', label: tx.nav.profile, Icon: UserRound },
    { to: '/app/cv', label: tx.account.cv, Icon: FileText },
    ...(hackOnly ? [] : [{ to: '/guides', label: tx.nav.guides, Icon: BookOpen, phoneOnly: true }, { to: '/app/ai', label: tx.nav.ai, Icon: PenLine }]),
    { to: '/app/community', label: community, Icon: UsersRound, phoneOnly: !hackOnly },
    { to: '/app/profile?tab=settings', label: tx.account.settings, Icon: Settings },
    ...(profile?.is_admin
      ? [
          { to: '/admin', label: tx.nav.admin, Icon: Shield },
          { to: '/student', label: tx.nav.student, Icon: GraduationCap },
          { to: '/app/discover', label: `${discovery === 'hackathons' ? ht.hackathons : discovery === 'both' ? ht.both : ht.volunteering} (${ht.change})`, Icon: Compass },
        ]
      : []),
  ];

  return (
    <DataProvider>
      <div className={`app-surface flex min-h-screen flex-col ${showTabs ? '[--tabbar:4rem] md:[--tabbar:0px]' : '[--tabbar:0px]'}`}>
        {guest ? (
          <Navbar back={back} />
        ) : (
          <header className="sticky top-0 z-40 top-bar print:hidden">
            <div className="container-x flex h-16 items-center gap-2">
              {/* Signed-in users never go back to the landing page from the logo. */}
              <Link to={homeFor(profile)} className="flex shrink-0 items-center gap-2 text-xl font-bold tracking-tight text-ink">
                <Logo className="h-8 w-8" />
                {BRAND}
              </Link>
              {!onboarding && (
                <nav aria-label="App" className="ml-3 hidden items-center md:flex">
                  {main.map((item) => (
                    <TopLink key={item.to} to={item.to} end={item.end} label={item.label} active={item.active} />
                  ))}
                  {!hackOnly && <TopLink to="/app/community" label={community} />}
                </nav>
              )}
              <div className="ml-auto">
                <SiteMenu label={tx.account.menu} button={<Avatar profile={profile} />}>
                  <p className="truncate px-3 pb-2 pt-1 text-sm text-slate-600">{profile?.full_name || profile?.email}</p>
                  <ul className="border-t border-line py-2">
                    {account.map(({ to, label, Icon, phoneOnly }) => (
                      <li key={to} className={phoneOnly ? 'md:hidden' : ''}>
                        <Link to={to} className={menuItemClass}>
                          <Icon className="h-5 w-5 text-slate-500" aria-hidden="true" />
                          {label}
                        </Link>
                      </li>
                    ))}
                  </ul>
                  <DisplaySettings />
                  <div className="mt-2 border-t border-line pt-2">
                    <button type="button" onClick={logout} className={menuItemClass}>
                      <LogOut className="h-5 w-5 text-slate-500" aria-hidden="true" />
                      {tx.nav.logout}
                    </button>
                  </div>
                </SiteMenu>
              </div>
            </div>
          </header>
        )}

        {backend.mode === 'demo' && <p className="border-b border-amber-200 bg-amber-50 px-4 py-2 text-center text-sm text-amber-900 print:hidden">{tx.demoBanner}</p>}

        <main id="main" className="container-x flex-1 pb-[calc(var(--tabbar)+1.5rem)] pt-5 sm:pt-8 print:max-w-none print:p-0">
          {/* Each page settles into place; filters and tabs on the same page don't replay it. */}
          <div key={location.pathname} className="page-in">
            <Outlet />
          </div>
        </main>

        {showTabs && (
          <nav
            className="fixed inset-x-0 bottom-0 z-40 grid h-[calc(4rem+env(safe-area-inset-bottom))] border-t border-line bg-white pb-[env(safe-area-inset-bottom)] md:hidden print:hidden"
            style={{ gridTemplateColumns: `repeat(${tabs.length}, minmax(0, 1fr))` }}
            aria-label="App"
          >
            {tabs.map((item) => (
              <NavLink
                key={item.to}
                to={item.to}
                end={item.end}
                className={({ isActive }) =>
                  `flex min-w-0 flex-col items-center justify-center gap-1 text-[0.75rem] font-medium leading-none transition-colors ${(item.active ?? isActive) ? 'text-brand-700' : 'text-slate-500'}`
                }
              >
                <item.Icon className="h-[1.375rem] w-[1.375rem]" aria-hidden="true" />
                <span className="max-w-full truncate px-0.5">{item.label}</span>
              </NavLink>
            ))}
          </nav>
        )}
      </div>
    </DataProvider>
  );
}
