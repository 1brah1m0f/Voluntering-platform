import { Menu } from 'lucide-react';
import { Link, NavLink } from 'react-router-dom';
import { useLang } from '../i18n';
import { Logo } from './Icons';
import { DisplaySettings, SiteMenu, menuItemClass } from './SiteMenu';

/** Top bar for guests, on the landing page and on every public page. `back` returns them here after signing in. */
export default function Navbar({ back }: { back?: { from: string } }) {
  const { t } = useLang();
  const links = [
    { to: '/app', label: t.nav.opportunities, end: true },
    { to: '/app/map', label: t.nav.map },
    { to: '/app/chat', label: t.nav.chat },
    { to: '/programs', label: t.nav.local },
    // Not enough room for the fifth one on a tablet: it is in the menu there.
    { to: '/guides', label: t.nav.guides, wide: true },
  ];
  return (
    <header className="sticky top-0 z-50 band print:hidden">
      <a href="#main" className="sr-only focus:not-sr-only focus:absolute focus:left-4 focus:top-2 focus:z-10 focus:rounded-md focus:bg-white focus:px-3 focus:py-2">
        {t.nav.skip}
      </a>
      <div className="container-x flex h-16 items-center gap-2 sm:gap-3 lg:gap-6">
        <Link to="/" className="logo-link flex shrink-0 items-center">
          <Logo />
        </Link>
        <nav aria-label={t.nav.menu} className="hidden items-center gap-1 md:flex">
          {links.map((l) => (
            <NavLink
              key={l.to}
              to={l.to}
              end={l.end}
              className={({ isActive }) => `${l.wide ? 'max-lg:hidden ' : ''}whitespace-nowrap rounded-full px-2.5 py-2 text-[0.9375rem] lg:px-3.5 font-medium transition-colors ${isActive ? 'bg-[#fff]/15 text-[#fff] ring-1 ring-[#fff]' : 'text-[#fff]/90 hover:bg-[#fff]/10 hover:text-[#fff]'}`}
            >
              {l.label}
            </NavLink>
          ))}
        </nav>
        <div className="ml-auto flex items-center gap-1 sm:gap-2">
          <Link to="/login" state={back} className="hidden whitespace-nowrap rounded-lg px-3 py-2 text-[0.9375rem] font-semibold transition-colors hover:bg-[#fff]/10 sm:block">
            {t.nav.login}
          </Link>
          <Link to="/register" state={back} className="btn-band">
            {t.nav.cta}
          </Link>
          <SiteMenu label={t.nav.menu} button={<Menu className="h-6 w-6" aria-hidden="true" />}>
            <ul className="pb-2 lg:hidden">
              {links.map((l) => (
                <li key={l.to} className={l.wide ? '' : 'md:hidden'}>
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
            <div className="max-lg:contents lg:[&>div]:border-t-0 lg:[&>div]:pt-0">
              <DisplaySettings />
            </div>
          </SiteMenu>
        </div>
      </div>
    </header>
  );
}
