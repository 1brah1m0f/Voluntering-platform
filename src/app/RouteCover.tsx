import { hueStyle, KIND_LOOK } from '../lib/kinds';
import { useSeen } from '../lib/motion';
import { useRouteMap } from '../lib/routeMap';
import { COUNTRY_COORDS } from './geo';
import { countryCode } from './personal';
import type { Opportunity } from './types';

const BAKU = { lat: 40.41, lng: 49.87 };
const LOCAL = new Set(['Azərbaycan', 'Azerbaijan']);

/** A square around the outline, leaving the top left corner to the icon. */
function frame([x, y, w, h]: [number, number, number, number]) {
  const side = Math.max(w, h) * 1.55;
  return `${x + w / 2 - side * 0.55} ${y + h / 2 - side * 0.57} ${side} ${side}`;
}

/** Where the trip goes, as a line from Baku in its real direction; longer line, longer way. */
function route(country: string) {
  const to = COUNTRY_COORDS[country];
  if (!to || LOCAL.has(country)) return null;
  const x = (to.lng - BAKU.lng) * Math.cos((47 * Math.PI) / 180);
  const y = BAKU.lat - to.lat;
  const far = Math.hypot(x, y);
  const len = 34 + Math.min(1, far / 42) * 34;
  const [ux, uy] = [x / far, y / far];
  // Centre the line in the square.
  const [sx, sy] = [50 - (ux * len) / 2, 56 - (uy * len) / 2];
  const [ex, ey] = [sx + ux * len, sy + uy * len];
  const lift = len * 0.42;
  return { sx, sy, ex, ey, d: `M${sx} ${sy}Q${(sx + ex) / 2} ${(sy + ey) / 2 - lift} ${ex} ${ey}` };
}

/**
 * The picture of an opportunity: the country's outline in its kind's colour, or the way there
 * from Baku when there is no outline. There are no photos in the data to show instead.
 */
export function RouteCover({ o, className = 'h-28 w-28' }: { o: Pick<Opportunity, 'kind' | 'country' | 'is_online'>; className?: string }) {
  const { color, Icon } = KIND_LOOK[o.kind];
  const [ref, seen] = useSeen<HTMLSpanElement>();
  const map = useRouteMap();
  const code = o.is_online ? '' : countryCode(o.country);
  const box = map?.BOXES[code];
  const r = o.is_online || box || !map ? null : route(o.country);
  return (
    <span ref={ref} aria-hidden="true" style={hueStyle(color)} className={`tint hue relative block shrink-0 overflow-hidden rounded-lg ${className}`}>
      {map && box && (
        <svg
          viewBox={frame(box)}
          className="absolute inset-0 h-full w-full transition duration-700 ease-openly"
          style={{ opacity: seen ? 1 : 0, transform: seen ? 'none' : 'translateY(10%)' }}
        >
          <path d={map.SHAPES[code]} fill="currentColor" opacity="0.8" />
        </svg>
      )}
      {!box && (
        <svg viewBox="0 0 100 100" className="absolute inset-0 h-full w-full" fill="none" stroke="currentColor" strokeLinecap="round">
          {r ? (
            <>
              <path
                d={r.d}
                strokeWidth="2.6"
                pathLength={1}
                strokeDasharray="1"
                strokeDashoffset={seen ? 0 : 1}
                className="transition-[stroke-dashoffset] duration-900 ease-openly"
              />
              <circle cx={r.sx} cy={r.sy} r="3.4" fill="var(--surface-card)" strokeWidth="2.6" />
              <circle
                cx={r.ex}
                cy={r.ey}
                r="5"
                fill="currentColor"
                stroke="none"
                className="transition-transform delay-500 duration-300 ease-openly"
                style={{ transformBox: 'fill-box', transformOrigin: 'center', transform: seen ? 'none' : 'scale(0)' }}
              />
            </>
          ) : (
            // Online: no way to go, so rings around one point.
            o.is_online &&
            [10, 21, 32, 43].map((radius, i) => (
              <circle
                key={radius}
                cx="62"
                cy="64"
                r={radius}
                strokeWidth="2.2"
                opacity={0.85 - i * 0.2}
                className="transition-transform duration-700 ease-openly"
                style={{ transformBox: 'fill-box', transformOrigin: 'center', transform: seen ? 'none' : 'scale(0.5)', transitionDelay: `${i * 60}ms` }}
              />
            ))
          )}
        </svg>
      )}
      <Icon className="absolute left-[9%] top-[9%] h-[22%] w-[22%]" strokeWidth={2} />
    </span>
  );
}
