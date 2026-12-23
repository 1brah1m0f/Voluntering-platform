import { Menu } from 'lucide-react';
import { Link, NavLink } from 'react-router-dom';
import { BRAND } from '../config';
import { useLang } from '../i18n';
import { Logo } from './Icons';
import { DisplaySettings, SiteMenu, menuItemClass } from './SiteMenu';

/** Top bar for guests, on the landing page and on every public page. `back` returns them here after signing in. */
export default function Navbar({ back }: { back?: { from: string } }) {
  const { t } = useLang();
  const links = [
    { to: '/app', label: t.nav.opportunities, end: true },
    { to: '/app/map', label: t.nav.map },
    { to: '/guides', label: t.nav.guides },
  ];
  return (
    <header className="sticky top-0 z-50 top-bar print:hidden">
      <a href="#main" className="sr-only focus:not-sr-only focus:absolute focus:left-4 focus:top-2 focus:z-10 focus:rounded-md focus:bg-white focus:px-3 focus:py-2">
        {t.nav.skip}
      </a>
      <div className="container-x flex h-16 items-center gap-2 sm:gap-6">
        <Link to="/" className="flex shrink-0 items-center gap-2 text-xl font-bold tracking-tight text-ink">
          <Logo className="h-8 w-8" />
          {BRAND}
        </Link>
        <nav aria-label={t.nav.menu} className="hidden items-center gap-1 md:flex">
          {links.map((l) => (
            <NavLink
              key={l.to}
              to={l.to}
              end={l.end}
              className={({ isActive }) => `rounded-full px-3.5 py-2 text-[0.9375rem] font-medium transition-colors ${isActive ? 'nav-on bg-[rgb(20_37_43/0.07)] text-ink' : 'text-slate-600 hover:text-ink'}`}
            >
              {l.label}
            </NavLink>
          ))}
        </nav>
        <div className="ml-auto flex items-center gap-1 sm:gap-2">
          <Link to="/login" state={back} className="hidden rounded-lg px-3 py-2 text-[0.9375rem] font-semibold text-slate-700 transition-colors hover:text-brand-700 sm:block">
            {t.nav.login}
          </Link>
          <Link to="/register" state={back} className="btn-primary min-h-10! px-4! py-1.5! text-[0.9375rem]">
            {t.nav.cta}
          </Link>
          <SiteMenu label={t.nav.menu} button={<Menu className="h-6 w-6" aria-hidden="true" />}>
            <ul className="pb-2 md:hidden">
              {links.map((l) => (
                <li key={l.to}>
                  <Link to={l.to} className={menuItemClass}>
                    {l.label}
                  </Link>
                </li>
              ))}
              <li className="sm:hidden">
                <Link to="/login" state={back} className={menuItemClass}>
                  {t.nav.login}
                </Link>
              </li>
            </ul>
            <div className="max-md:contents md:[&>div]:border-t-0 md:[&>div]:pt-0">
              <DisplaySettings />
            </div>
          </SiteMenu>
        </div>
      </div>
    </header>
  );
}
