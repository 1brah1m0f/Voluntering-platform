import type { ReactNode } from 'react';
import { CalendarDays, List, Map as MapIcon } from 'lucide-react';
import { NavLink } from 'react-router-dom';
import { useAppText } from './text';

/** List, map and calendar are three views of the same opportunities, so they share one title and switch. The search goes into `children`. `compact`: on phones only the switch, for the map. */
export function BrowseHeader({ sub, compact = false, children }: { sub: string; compact?: boolean; children?: ReactNode }) {
  const { tx } = useAppText();
  const views = [
    { to: '/app', label: tx.views.list, Icon: List },
    { to: '/app/map', label: tx.views.map, Icon: MapIcon },
    { to: '/app/calendar', label: tx.views.calendar, Icon: CalendarDays },
  ];
  return (
    <header data-band className="page-band">
      <div className="flex flex-col gap-4 sm:flex-row sm:items-end sm:justify-between">
        <div className={compact ? 'max-sm:sr-only' : ''}>
          <h1 className="text-2xl font-bold leading-tight text-[#fff] sm:text-3xl">{tx.list.title}</h1>
          <p className="mt-1 text-[#fff]/85">{sub}</p>
        </div>
        <nav aria-label={tx.views.label} className="grid shrink-0 grid-cols-3 rounded-xl bg-[#fff]/15 p-1">
          {views.map(({ to, label, Icon }) => (
            <NavLink
              key={to}
              to={to}
              end
              className={({ isActive }) =>
                `inline-flex min-h-10 items-center justify-center gap-2 rounded-lg px-3 text-sm font-semibold transition-colors duration-150 sm:px-4 ${isActive ? 'bg-[#fff] text-[#003b95]' : 'text-[#fff] hover:bg-[#fff]/10'}`
              }
            >
              <Icon className="h-4 w-4 shrink-0 max-[359px]:hidden" aria-hidden="true" />
              {label}
            </NavLink>
          ))}
        </nav>
      </div>
      {children && <div className="mt-4 sm:mt-5">{children}</div>}
    </header>
  );
}
