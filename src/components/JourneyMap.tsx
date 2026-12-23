import { useEffect, useMemo, useRef, useState } from 'react';
import { Link } from 'react-router-dom';
import { countryCode } from '../app/personal';
import { DaysLeft } from '../app/OpportunityRow';
import type { Opportunity } from '../app/types';
import { useLang } from '../i18n';
import { hueStyle, KIND_LOOK } from '../lib/kinds';
import { prefersReducedMotion, useScrollThrough } from '../lib/motion';
import { useRouteMap, type RouteMap } from '../lib/routeMap';

type Stop = { country: string; items: Opportunity[]; at: [number, number] };

// How far the drawing reaches above and below its frame (clipExtent in build-route-map.mjs).
const MAP_REACH = { top: -220, h: 1220 };
const MAX_STOPS = 5;
const HOME = new Set(['Azərbaycan', 'Azerbaijan']);

const LOW = '(max-height: 619px)';
/** A phone on its side, or a very small one: too low to hold the map and its card on one screen. */
function useLowScreen() {
  const [low, setLow] = useState(() => window.matchMedia(LOW).matches);
  useEffect(() => {
    const q = window.matchMedia(LOW);
    const on = () => setLow(q.matches);
    q.addEventListener('change', on);
    return () => q.removeEventListener('change', on);
  }, []);
  return low;
}

/** From Baku to a stop, lifted like a flight line. */
function arc([x1, y1]: [number, number], [x2, y2]: [number, number]) {
  const lift = Math.hypot(x2 - x1, y2 - y1) * 0.26;
  return `M${x1} ${y1}Q${(x1 + x2) / 2} ${(y1 + y2) / 2 - lift} ${x2} ${y2}`;
}

/** Frames Baku, the stop and the line between them inside the visible part of the panel. */
function camera(map: RouteMap, stops: Stop[], size: { w: number; h: number }) {
  const card = size.w >= 480 ? 150 : 0; // the card lies over the bottom on wide panels
  const pad = Math.min(56, size.w * 0.11);
  const pts = [map.BAKU, ...stops.map((s) => s.at)];
  const xs = pts.map((p) => p[0]);
  const ys = pts.map((p) => p[1]);
  const [x0, x1] = [Math.min(...xs) - 26, Math.max(...xs) + 26];
  // The top of the highest line, and room for the "Bakı" label.
  const top = Math.min(...stops.map((s) => Math.min(s.at[1], (s.at[1] + map.BAKU[1]) / 2 - Math.hypot(s.at[0] - map.BAKU[0], s.at[1] - map.BAKU[1]) * 0.14)));
  const [y0, y1] = [top - 24, Math.max(...ys) + 40];
  const min = Math.max(size.w / map.MAP_W, size.h / MAP_REACH.h);
  const scale = Math.max(min, Math.min((size.w - pad * 2) / (x1 - x0), (size.h - card - pad * 1.5) / (y1 - y0), min * 1.9));
  const clamp = (v: number, lo: number, hi: number) => Math.min(hi, Math.max(lo, v));
  return {
    scale,
    x: clamp(size.w / 2 - ((x0 + x1) / 2) * scale, size.w - (map.MAP_W + 60) * scale, 60 * scale),
    y: clamp((size.h - card) / 2 - ((y0 + y1) / 2) * scale, size.h - (MAP_REACH.top + MAP_REACH.h) * scale, -MAP_REACH.top * scale),
  };
}

/**
 * "Where can I go from Baku?" Scrolling moves from country to country: the line is drawn,
 * the country lights up and its next opportunity is shown. Real data, soonest first.
 * With reduced motion (or a single country) it is a plain map with every line drawn.
 */
export default function JourneyMap({ open }: { open: Opportunity[] | null }) {
  const { t } = useLang();
  const map = useRouteMap();
  const [active, setActive] = useState(0);
  const [still] = useState(prefersReducedMotion);
  const low = useLowScreen();
  const root = useRef<HTMLElement>(null);
  const chips = useRef<HTMLUListElement>(null);
  const [panel, setPanel] = useState<HTMLDivElement | null>(null);
  const [size, setSize] = useState({ w: 700, h: 600 });

  useEffect(() => {
    if (!panel) return;
    const ro = new ResizeObserver(() => setSize({ w: panel.clientWidth, h: panel.clientHeight }));
    ro.observe(panel);
    return () => ro.disconnect();
  }, [panel]);

  const stops = useMemo<Stop[]>(() => {
    if (!map || !open) return [];
    const by = new Map<string, Opportunity[]>();
    for (const o of open) if (!o.is_online && !HOME.has(o.country) && map.POINTS[o.country]) by.set(o.country, [...(by.get(o.country) ?? []), o]);
    return [...by].slice(0, MAX_STOPS).map(([country, items]) => ({ country, items, at: map.POINTS[country] }));
  }, [map, open]);

  const pinned = !still && !low && stops.length > 1;
  useScrollThrough(root, (p) => setActive(Math.min(stops.length - 1, Math.floor(p * stops.length))), pinned);

  // On phones the countries are a sideways strip: keep the current one in sight.
  useEffect(() => {
    const ul = chips.current;
    const li = ul?.children[active] as HTMLElement | undefined;
    if (ul && li) ul.scrollTo({ left: li.offsetLeft - ul.offsetLeft - 16, behavior: still ? 'auto' : 'smooth' });
  }, [active, still]);

  if (!map || stops.length === 0) return null;
  const stop = stops[Math.min(active, stops.length - 1)];
  const next = stop.items[0];
  const look = KIND_LOOK[next.kind];
  const cam = camera(map, pinned ? [stop] : stops, size);
  const goTo = (i: number) => {
    const el = root.current;
    if (!el || !pinned) return setActive(i);
    const span = el.offsetHeight - window.innerHeight;
    window.scrollTo({ top: el.offsetTop + (span * (i + 0.5)) / stops.length, behavior: 'smooth' });
  };

  return (
    <section ref={root} aria-labelledby="journey-title" className="relative" style={pinned ? { height: `calc(100svh + ${stops.length * 62}svh)` } : undefined}>
      <div
        className={`container-x flex flex-col gap-4 py-6 lg:grid lg:grid-cols-[21rem_minmax(0,1fr)] lg:gap-10 ${pinned ? 'sticky top-16 h-[calc(100svh-4rem)] lg:items-center' : 'lg:items-center lg:py-16'}`}
      >
        <div className="flex min-h-0 flex-col">
          <h2 id="journey-title" className="section-title">
            {t.journey.title}
          </h2>
          <p className="mt-2 hidden text-slate-600 sm:block lg:text-lg">{t.journey.sub}</p>
          <ul ref={chips} className="mt-3 flex gap-1.5 overflow-x-auto pb-1 [scrollbar-width:none] lg:mt-7 lg:flex-col lg:gap-1 lg:overflow-visible">
            {stops.map((s, i) => {
              const on = s === stop;
              return (
                <li key={s.country} className="shrink-0">
                  <button
                    type="button"
                    aria-pressed={on}
                    onClick={() => goTo(i)}
                    style={hueStyle(KIND_LOOK[s.items[0].kind].color)}
                    className={`flex min-h-11 w-full items-center gap-3 rounded-full px-4 text-left font-semibold transition duration-300 ease-openly lg:rounded-lg ${on ? 'tint text-ink' : 'text-slate-500 hover:text-ink'}`}
                  >
                    <span aria-hidden="true" className={`h-2.5 w-2.5 rounded-full transition-transform duration-300 ease-openly ${on ? 'scale-125 bg-(--k)' : 'bg-slate-300'}`} />
                    <span className="flex-1">{s.country}</span>
                    <span className="hidden text-sm font-medium text-slate-600 lg:inline">{t.journey.count(s.items.length)}</span>
                  </button>
                </li>
              );
            })}
          </ul>
          <Link to="/app/map" className="mt-5 hidden self-start font-semibold text-brand-700 underline underline-offset-4 lg:inline-block">
            {t.journey.all}
          </Link>
        </div>

        <div className="relative flex min-h-0 flex-1 flex-col gap-3 lg:h-[min(76svh,44rem)]">
          <div ref={setPanel} className={`overflow-hidden rounded-3xl bg-(--sea) lg:h-auto lg:flex-1 ${pinned ? 'min-h-72 flex-1 max-sm:max-h-[28rem]' : 'h-80 sm:h-96'}`}>
            <svg viewBox={`0 0 ${size.w} ${size.h}`} className="block h-full w-full" role="img" aria-label={t.journey.alt(stops.map((s) => s.country).join(', '))}>
              <g style={{ transform: `translate(${cam.x}px, ${cam.y}px) scale(${cam.scale})`, transition: 'transform 1s var(--ease-openly)' }}>
                <path d={map.LAND} fill="var(--land)" />
                {map.SHAPES.AZ && <path d={map.SHAPES.AZ} fill="color-mix(in oklab, #ffb700 75%, var(--land))" />}
                {stops.map((s) => {
                  const shape = map.SHAPES[countryCode(s.country)];
                  const on = !pinned || s === stop;
                  return shape ? (
                    <path key={s.country} d={shape} fill={KIND_LOOK[s.items[0].kind].color} style={{ opacity: on ? 0.85 : 0.14, transition: 'opacity 0.6s var(--ease-openly)' }} />
                  ) : null;
                })}
                {stops.map((s, i) => {
                  const drawn = !pinned || i <= active;
                  const on = !pinned || s === stop;
                  const color = KIND_LOOK[s.items[0].kind].color;
                  return (
                    <g key={s.country} style={{ opacity: on ? 1 : drawn ? 0.35 : 0, transition: 'opacity 0.5s var(--ease-openly)' }}>
                      <path
                        d={arc(map.BAKU, s.at)}
                        fill="none"
                        stroke={color}
                        strokeWidth={3.5 / cam.scale}
                        strokeLinecap="round"
                        pathLength={1}
                        strokeDasharray={1}
                        style={{ strokeDashoffset: drawn ? 0 : 1, transition: 'stroke-dashoffset 1.1s var(--ease-openly)' }}
                      />
                      <circle cx={s.at[0]} cy={s.at[1]} r={8 / cam.scale} fill={color} stroke="var(--surface-card)" strokeWidth={3 / cam.scale} />
                    </g>
                  );
                })}
                <circle cx={map.BAKU[0]} cy={map.BAKU[1]} r={8 / cam.scale} fill="var(--text-primary)" stroke="var(--surface-card)" strokeWidth={3 / cam.scale} />
                <text x={map.BAKU[0]} y={map.BAKU[1] + 30 / cam.scale} textAnchor="middle" fontSize={17 / cam.scale} fontWeight={650} fill="var(--text-primary)">
                  {t.journey.baku}
                </text>
              </g>
            </svg>
          </div>

          {/* The stop's next opportunity. A new key per stop, so the card arrives with its line. */}
          <Link
            key={next.id}
            to={`/o/${next.id}`}
            style={hueStyle(look.color)}
            className="page-in rounded-2xl bg-white p-4 shadow-card transition-shadow hover:shadow-lift sm:absolute sm:bottom-5 sm:right-5 sm:w-80 sm:shadow-soft"
          >
            <span className="flex items-center justify-between gap-3">
              <span className="hue inline-flex items-center gap-2 text-sm font-semibold">
                <look.Icon className="h-4 w-4" aria-hidden="true" />
                {next.city ? `${next.city}, ${next.country}` : next.country}
              </span>
              <DaysLeft deadline={next.deadline} />
            </span>
            <span className="mt-1.5 block text-[1.0625rem] font-semibold leading-snug text-ink">{next.title}</span>
            <span className="mt-1 block text-sm text-slate-600">{next.program}</span>
          </Link>
        </div>
      </div>
    </section>
  );
}
