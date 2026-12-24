import { Link } from 'react-router-dom';
import { BRAND, CONTACT_EMAIL, SOCIAL_LINKS } from '../config';
import { useLang } from '../i18n';
import { InstallLink } from './InstallPrompt';

export default function Footer() {
  const { t } = useLang();
  const link = 'inline-block py-1 text-slate-700 hover:text-brand-700 hover:underline';
  const pages = [
    { to: '/app', label: t.nav.opportunities },
    { to: '/app/calendar', label: t.nav.calendar },
    { to: '/programs', label: t.nav.local },
    { to: '/guides', label: t.nav.guides },
  ];
  return (
    <footer className="border-t border-line">
      <div className="container-x py-10">
        <div className="flex flex-col gap-8 md:flex-row md:justify-between">
          <div className="max-w-md">
            <p className="text-lg font-bold text-ink">{BRAND}</p>
            <p className="mt-1 text-slate-600">{t.footer.tagline}</p>
            <div className="mt-4">
              <InstallLink />
            </div>
          </div>
          <div className="flex flex-wrap gap-x-16 gap-y-6">
            <nav aria-label={BRAND}>
              <ul>
                {pages.map((l) => (
                  <li key={l.to}>
                    <Link to={l.to} className={link}>
                      {l.label}
                    </Link>
                  </li>
                ))}
              </ul>
            </nav>
            <ul>
              <li>
                <a href={`mailto:${CONTACT_EMAIL}`} className={link}>
                  {CONTACT_EMAIL}
                </a>
              </li>
              {SOCIAL_LINKS.instagram && (
                <li>
                  <a href={SOCIAL_LINKS.instagram} target="_blank" rel="noopener noreferrer" className={link}>
                    Instagram
                  </a>
                </li>
              )}
              {SOCIAL_LINKS.telegram && (
                <li>
                  <a href={SOCIAL_LINKS.telegram} target="_blank" rel="noopener noreferrer" className={link}>
                    Telegram
                  </a>
                </li>
              )}
            </ul>
          </div>
        </div>
        <p className="mt-8 border-t border-line pt-5 text-sm text-slate-600">
          © {new Date().getFullYear()} {BRAND}. {t.footer.disclaimer}
        </p>
      </div>
    </footer>
  );
}
