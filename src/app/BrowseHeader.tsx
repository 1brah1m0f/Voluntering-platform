import type { ReactNode } from 'react';
import { CalendarDays, List, Map as MapIcon } from 'lucide-react';
import { NavLink } from 'react-router-dom';
import { useAppText } from './text';

/** List, map and calendar are three views of the same opportunities, so they share one title and switch. */
export function BrowseHeader({ sub, children }: { sub: string; children?: ReactNode }) {
  const { tx } = useAppText();
  const views = [
    { to: '/app', label: tx.views.list, Icon: List },
    { to: '/app/map', label: tx.views.map, Icon: MapIcon },
    { to: '/app/calendar', label: tx.views.calendar, Icon: CalendarDays },
  ];
  return (
    <header className="mb-5 flex flex-col gap-4 sm:mb-6 sm:flex-row sm:items-end sm:justify-between">
      <div>
        <h1 className="page-title">{tx.list.title}</h1>
        <p className="mt-1 text-slate-600">{sub}</p>
        {children}
      </div>
      <nav aria-label={tx.views.label} className="grid shrink-0 grid-cols-3 rounded-full bg-white p-1 shadow-card">
        {views.map(({ to, label, Icon }) => (
          <NavLink
            key={to}
            to={to}
            end
            className={({ isActive }) =>
              `inline-flex min-h-10 items-center justify-center gap-2 rounded-full px-3 text-sm sm:px-4 font-semibold transition duration-200 ease-openly ${isActive ? 'bg-brand-600 text-white' : 'text-slate-600 hover:text-ink'}`
            }
          >
            <Icon className="h-4 w-4 shrink-0 max-[359px]:hidden" aria-hidden="true" />
            {label}
          </NavLink>
        ))}
      </nav>
    </header>
  );
}
