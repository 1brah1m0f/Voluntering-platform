import { useEffect, useState } from 'react';
import { Download } from 'lucide-react';
import { Link } from 'react-router-dom';
import type { Platform } from '../content/guides';
import { useLang } from '../i18n';

// Chrome, Edge and Android browsers fire this when the PWA can be installed.
interface BeforeInstallPromptEvent extends Event {
  prompt: () => Promise<void>;
  userChoice: Promise<{ outcome: 'accepted' | 'dismissed' }>;
}

// After "Later" or the close button, ask again after two weeks.
const DISMISS_DAYS = 14;
const SHOW_DELAY_MS = 1500;

// The event can fire before React mounts, so catch it as soon as this module loads.
let deferred: BeforeInstallPromptEvent | null = null;
const listeners = new Set<() => void>();
if (typeof window !== 'undefined') {
  window.addEventListener('beforeinstallprompt', (e) => {
    e.preventDefault();
    deferred = e as BeforeInstallPromptEvent;
    listeners.forEach((fn) => fn());
  });
  window.addEventListener('appinstalled', () => {
    deferred = null;
    listeners.forEach((fn) => fn());
  });
}

const isStandalone = () =>
  window.matchMedia('(display-mode: standalone)').matches || (navigator as Navigator & { standalone?: boolean }).standalone === true;
// iPadOS reports itself as a Mac; touch support tells them apart.
const isIos = () => /iphone|ipad|ipod/i.test(navigator.userAgent) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
const isMobile = () => isIos() || /android|mobile/i.test(navigator.userAgent);

/** The visitor's device, to open the matching tab of the install guide. */
export function detectPlatform(): Platform {
  if (isIos()) return /CriOS/i.test(navigator.userAgent) ? 'ios-chrome' : 'ios-safari';
  return /android/i.test(navigator.userAgent) ? 'android' : 'desktop';
}

function recentlyDismissed(key: string) {
  try {
    const at = Number(localStorage.getItem(key));
    return at > 0 && Date.now() - at < DISMISS_DAYS * 864e5;
  } catch {
    return false;
  }
}

/**
 * Install state shared by the landing banner, the hero link and the home card. `dismissKey`
 * keeps each place's "Later" separate (none: it can't be dismissed). iOS has no install
 * event, so there `show` means "point to the install guide".
 */
function useInstall(dismissKey?: string) {
  const [canPrompt, setCanPrompt] = useState(!!deferred);
  const [hidden, setHidden] = useState(() => isStandalone() || (!!dismissKey && recentlyDismissed(dismissKey)));
  const [ios] = useState(isIos);
  const [mobile] = useState(isMobile);

  useEffect(() => {
    const sync = () => setCanPrompt(!!deferred);
    listeners.add(sync);
    return () => {
      listeners.delete(sync);
    };
  }, []);

  const dismiss = () => {
    try {
      if (dismissKey) localStorage.setItem(dismissKey, String(Date.now()));
    } catch {
      // Private mode: it just shows again next visit.
    }
    setHidden(true);
  };

  // The browser allows one prompt per event; afterwards the guide is the fallback.
  const install = async () => {
    if (!deferred) return 'dismissed';
    await deferred.prompt();
    const { outcome } = await deferred.userChoice;
    deferred = null;
    setCanPrompt(false);
    if (outcome === 'dismissed') dismiss();
    else setHidden(true);
    return outcome;
  };

  return { show: !hidden && (canPrompt || ios), installed: hidden && isStandalone(), canPrompt, iosGuide: ios && !canPrompt, mobile, install, dismiss };
}

const GUIDE = '/guides/install-app';

/**
 * Notification-style card at the bottom of the landing page inviting guests to install the app.
 * Android / desktop: opens the browser's install dialog. iPhone: links to the install guide.
 */
export default function InstallPrompt() {
  const { t } = useLang();
  const { show, iosGuide, mobile, install, dismiss } = useInstall('openly:install-dismissed');
  const [ready, setReady] = useState(false);

  useEffect(() => {
    const timer = window.setTimeout(() => setReady(true), SHOW_DELAY_MS);
    return () => window.clearTimeout(timer);
  }, []);

  if (!show) return null;

  return (
    <div
      role="dialog"
      aria-labelledby="install-title"
      className={`fixed inset-x-4 bottom-4 z-60 mx-auto max-w-md rounded-2xl border border-line bg-white p-4 shadow-soft transition duration-200 ease-out ${ready ? '' : 'pointer-events-none translate-y-4 opacity-0'}`}
    >
      <p id="install-title" className="font-semibold text-ink">
        {mobile ? t.installApp.titlePhone : t.installApp.titleDesktop}
      </p>
      <p className="mt-1 text-[0.9375rem] text-slate-600">{iosGuide ? t.installApp.iosText : t.installApp.text}</p>
      <div className="mt-3 flex gap-2">
        {iosGuide ? (
          <Link to={GUIDE} onClick={dismiss} className="btn-primary flex-1">
            {t.installApp.iosHow}
          </Link>
        ) : (
          <button type="button" onClick={install} className="btn-primary flex-1">
            {t.installApp.install}
          </button>
        )}
        <button type="button" onClick={dismiss} className="btn-secondary">
          {t.installApp.later}
        </button>
      </div>
    </div>
  );
}

/** Compact card for the signed-in home page (/app/home), same behaviour as the banner. */
export function InstallCard({ className = '' }: { className?: string }) {
  const { t } = useLang();
  const { show, iosGuide, mobile, install, dismiss } = useInstall('openly:install-home-dismissed');
  if (!show) return null;

  return (
    <section aria-labelledby="install-card-title" className={`rounded-2xl border border-line bg-white p-4 sm:p-5 ${className}`}>
      <h2 id="install-card-title" className="font-semibold">
        {mobile ? t.installApp.titlePhone : t.installApp.titleDesktop}
      </h2>
      <p className="mt-1 text-[0.9375rem] text-slate-600">{iosGuide ? t.installApp.iosText : t.installApp.text}</p>
      <div className="mt-3 flex gap-2">
        {iosGuide ? (
          <Link to={GUIDE} className="btn-secondary flex-1 px-3!">
            {t.installApp.iosHow}
          </Link>
        ) : (
          <button type="button" onClick={install} className="btn-secondary flex-1 px-3!">
            {t.installApp.install}
          </button>
        )}
        <button type="button" onClick={dismiss} className="min-h-11 px-3 font-semibold text-slate-600 hover:text-ink">
          {t.installApp.later}
        </button>
      </div>
    </section>
  );
}

/**
 * Always-visible install link under the landing hero buttons, for every browser.
 * Installs directly where the browser allows it; everywhere else it opens the guide
 * (with `hint`, as on the guide itself: shows the browser's menu steps instead).
 */
export function InstallLink({ hint }: { hint?: string }) {
  const { t } = useLang();
  const { installed, canPrompt, mobile, install } = useInstall();
  const [done, setDone] = useState(false);
  const [showHint, setShowHint] = useState(false);
  if (installed || done) return null;

  const body = (
    <>
      <Download className="h-4 w-4 shrink-0" aria-hidden="true" />
      {mobile ? t.installApp.titlePhone : t.installApp.titleDesktop}
    </>
  );
  const cls = 'inline-flex min-h-11 items-center gap-2 text-left font-semibold text-brand-700 underline-offset-4 hover:underline';

  if (canPrompt) {
    return (
      <button type="button" onClick={() => install().then((outcome) => setDone(outcome === 'accepted'))} className={cls}>
        {body}
      </button>
    );
  }
  // On the guide itself the browser's menu steps replace the link back to the guide.
  if (hint) {
    return (
      <div>
        <button type="button" onClick={() => setShowHint(true)} aria-expanded={showHint} className={cls}>
          {body}
        </button>
        {showHint && <p className="mt-3 rounded-lg bg-brand-50 px-4 py-3 text-brand-900">{hint}</p>}
      </div>
    );
  }
  return (
    <Link to={GUIDE} className={cls}>
      {body}
    </Link>
  );
}
