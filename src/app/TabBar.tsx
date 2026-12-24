import { Bookmark, Compass, House, Menu, Sparkles, type LucideIcon } from 'lucide-react';
import { NavLink, useLocation } from 'react-router-dom';
import { useLang } from '../i18n';
import { useAuth } from './AuthContext';

const COPY = {
  az: { home: 'Ana səhifə', list: 'Fürsətlər', chat: 'AI çat', saved: 'Siyahım', menu: 'Menyu', label: 'Əsas bölmələr' },
  en: { home: 'Home', list: 'Explore', chat: 'AI chat', saved: 'My list', menu: 'Menu', label: 'Main sections' },
};

export type Tab = { to: string; label: string; Icon: LucideIcon; active?: boolean; from?: string };

/** The five sections of the app, in the same order as in the Android app. */
export function useTabs(): Tab[] {
  const { lang } = useLang();
  const { userId } = useAuth();
  const { pathname: path } = useLocation();
  const t = COPY[lang];
  const inMenu = ['/app/menu', '/app/profile', '/app/cv', '/app/ai', '/app/community', '/guides', '/programs', '/test'];
  return [
    { to: userId ? '/app/home' : '/', label: t.home, Icon: House, active: path === '/' || path === '/app/home' },
    { to: '/app', label: t.list, Icon: Compass, active: ['/app', '/app/map', '/app/calendar'].includes(path) || path.startsWith('/o/') },
    { to: '/app/chat', label: t.chat, Icon: Sparkles, active: path === '/app/chat' },
    // Guests sign in first, then land on their list.
    { to: userId ? '/app/tracker' : '/login', from: userId ? undefined : '/app/tracker', label: t.saved, Icon: Bookmark, active: path === '/app/tracker' },
    { to: '/app/menu', label: t.menu, Icon: Menu, active: inMenu.some((p) => path.startsWith(p)) },
  ];
}

/** Bottom bar on phones. The section you are in has a pill behind its icon. */
export function TabBar({ tabs }: { tabs: Tab[] }) {
  const { lang } = useLang();
  return (
    <nav
      className="fixed inset-x-0 bottom-0 z-40 grid h-[calc(4.25rem+env(safe-area-inset-bottom))] border-t border-line bg-white pb-[env(safe-area-inset-bottom)] md:hidden print:hidden"
      style={{ gridTemplateColumns: `repeat(${tabs.length}, minmax(0, 1fr))` }}
      aria-label={COPY[lang].label}
    >
      {tabs.map(({ to, label, Icon, active, from }) => (
        <NavLink
          key={label}
          to={to}
          state={from ? { from } : undefined}
          aria-current={active ? 'page' : undefined}
          className={`flex min-w-0 flex-col items-center justify-center gap-1 text-[0.75rem] font-medium leading-none ${active ? 'text-ink' : 'text-slate-600'}`}
        >
          <span className={`flex h-8 w-14 items-center justify-center rounded-full transition-colors duration-200 ease-openly ${active ? 'bg-brand-100 text-brand-900' : ''}`}>
            <Icon className="h-[1.375rem] w-[1.375rem]" strokeWidth={active ? 2.4 : 2} aria-hidden="true" />
          </span>
          <span className="max-w-full truncate px-0.5">{label}</span>
        </NavLink>
      ))}
    </nav>
  );
}
