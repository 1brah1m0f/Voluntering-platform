import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { useSearchParams } from 'react-router-dom';
import { ArrowLeft, ChevronRight, ChevronUp, Maximize2, Minus, Plus, Wifi, X } from 'lucide-react';
import L from 'leaflet';
import 'leaflet/dist/leaflet.css';
import './MapPage.css';
import { mainBox, useWorld, type World } from '../../lib/world';
import { useTheme } from '../../ThemeProvider';
import { BrowseHeader } from '../BrowseHeader';
import { useData } from '../DataContext';
import { COUNTRY_COORDS } from '../geo';
import { DaysLeft, OpportunityRow, RowList } from '../OpportunityRow';
import { byCountry } from '../panels';
import { countryCode, countryFlag as flag } from '../personal';
import { KINDS } from '../taxonomy';
import { useAppText } from '../text';
import type { Kind, Opportunity } from '../types';
import { Chip, ErrorState, SaveButton, Spinner } from '../ui';
import { daysUntil, isOpenEnded } from '../util';

const ONLINE = 'online';
const START: L.LatLngTuple = [48, 20];
const COPY = {
  az: { sub: 'Ölkəyə toxun, açıq fürsətlərini gör', all: 'Hamısı', n: (n: number) => `${n} fürsət`, first: 'İlk son tarix:', back: 'Bütün ölkələr', in: 'Yaxınlaşdır', out: 'Uzaqlaşdır', whole: 'Bütün xəritə', none: (c: string) => `${c}: hazırda açıq fürsət yoxdur`, empty: 'Bu növdə hazırda açıq fürsət yoxdur.', countries: 'Ölkələr' },
  en: { sub: 'Touch a country to see what is open there', all: 'All', n: (n: number) => (n === 1 ? '1 opportunity' : `${n} opportunities`), first: 'First deadline:', back: 'All countries', in: 'Zoom in', out: 'Zoom out', whole: 'Whole map', none: (c: string) => `${c}: nothing is open now`, empty: 'Nothing of this kind is open now.', countries: 'Countries' },
};

const calm = () => window.matchMedia('(prefers-reduced-motion: reduce)').matches;
const wide = () => window.matchMedia('(min-width: 1024px)').matches;

function features(world: World): GeoJSON.Feature[] {
  const points = (ring: number[]) => {
    const out: [number, number][] = [];
    for (let i = 0; i < ring.length; i += 2) out.push([ring[i] / 100, ring[i + 1] / 100]);
    out.push(out[0]);
    return out;
  };
  return Object.entries(world).map(([code, s]) => ({
    type: 'Feature',
    properties: { code, name: s.name },
    geometry: { type: 'MultiPolygon', coordinates: s.parts.map((part) => part.map(points)) },
  }));
}

/** Openings by country. Pressing a country brings its card, and swiping the cards moves the map. */
export default function MapPage() {
  const { tx, lang } = useAppText();
  const t = COPY[lang];
  const { theme } = useTheme();
  const { opportunities, error, reload } = useData();
  const world = useWorld();
  const [params, setParams] = useSearchParams();
  const chosen = params.get('country') ?? '';
  const [kind, setKind] = useState<Kind | ''>('');
  const [note, setNote] = useState('');
  const sheet = useRef<HTMLDialogElement>(null);

  const open = useMemo(() => (opportunities ?? []).filter((o) => o.published && daysUntil(o.deadline) >= 0).sort((a, b) => a.deadline.localeCompare(b.deadline)), [opportunities]);
  const used = useMemo(() => new Set(open.map((o) => o.kind)), [open]);
  const places = useMemo(() => {
    const list = open.filter((o) => !kind || o.kind === kind);
    const online = list.filter((o) => o.is_online);
    return [...byCountry(list), ...(online.length ? [[ONLINE, online] as [string, Opportunity[]]] : [])];
  }, [open, kind]);
  const here = places.find(([c]) => c === chosen);

  const box = useRef<HTMLDivElement>(null);
  const cards = useRef<HTMLUListElement>(null);
  const [map, setMap] = useState<L.Map | null>(null);
  const [land, setLand] = useState<L.GeoJSON | null>(null);

  const choose = useCallback((country: string) => setParams(country ? { country } : {}, { replace: true }), [setParams]);
  // What a press on the map does; read when it happens, so the map isn't built again when the list changes.
  const press = useRef<(code: string, name: string) => void>(() => undefined);
  press.current = (code, name) => {
    const found = places.find(([c]) => c !== ONLINE && countryCode(c) === code);
    choose(found ? found[0] : '');
    setNote(found ? '' : t.none(name));
  };
  useEffect(() => {
    if (!note) return;
    const timer = window.setTimeout(() => setNote(''), 2500);
    return () => window.clearTimeout(timer);
  }, [note]);

  useEffect(() => {
    if (!box.current) return;
    const move = !calm();
    const m = L.map(box.current, { center: START, zoom: wide() ? 4 : 3, zoomSnap: 0.25, minZoom: 1.5, maxZoom: 7, zoomControl: false, attributionControl: false, zoomAnimation: move, inertia: move, maxBounds: [[-60, -200], [84, 200]], maxBoundsViscosity: 0.8 });
    setMap(m);
    const resize = new ResizeObserver(() => m.invalidateSize({ pan: false }));
    resize.observe(box.current);
    return () => {
      resize.disconnect();
      m.remove();
      setMap(null);
      setLand(null);
    };
  }, []);

  useEffect(() => {
    if (!map || !world) return;
    const layer = L.geoJSON(features(world), {
      style: { weight: 0.8, fillOpacity: 1 },
      // Canvas: two hundred countries move smoothly on a phone.
      ...({ renderer: L.canvas({ padding: 0.6 }), smoothFactor: 0.6 } as object),
      onEachFeature: ({ properties }, l) => l.on('click', () => press.current(properties.code, properties.name)),
    }).addTo(map);
    setLand(layer);
    return () => {
      layer.remove();
    };
  }, [map, world]);

  // Colours follow the list, the choice and the theme.
  useEffect(() => {
    if (!land) return;
    const css = getComputedStyle(document.documentElement);
    const color = (name: string) => css.getPropertyValue(name).trim();
    const [empty, full, line] = [color('--land'), color('--place'), color('--border-subtle')];
    const withOpenings = new Set(places.map(([c]) => countryCode(c)));
    const on = chosen && chosen !== ONLINE ? countryCode(chosen) : '';
    land.setStyle((f) => {
      const code = f?.properties.code as string;
      return { color: line, fillColor: code === on ? '#ffb700' : withOpenings.has(code) ? full : empty };
    });
  }, [land, places, chosen, theme]);

  useEffect(() => {
    if (!map) return;
    const pins = places.filter(([c]) => c in COUNTRY_COORDS).map(([country, list]) => {
      const { lat, lng } = COUNTRY_COORDS[country];
      const label = `${country}, ${t.n(list.length)}`;
      // Only a flag and a number go into the HTML.
      const pin = L.marker([lat, lng], { icon: L.divIcon({ className: country === chosen ? 'is-chosen' : '', html: `<span class="map-pin"><span class="map-flag">${flag(country)}</span>${list.length}</span>`, iconSize: [44, 44] }), title: label, alt: label, zIndexOffset: country === chosen ? 1000 : 0 });
      pin.on('click', () => choose(country));
      pin.on('keydown', (e) => (e as unknown as { originalEvent: KeyboardEvent }).originalEvent.key === 'Enter' && choose(country));
      return pin.addTo(map);
    });
    return () => pins.forEach((p) => p.remove());
  }, [map, places, chosen, choose, t]);

  // The map goes to the chosen country, and back when nothing is chosen.
  useEffect(() => {
    if (!map || !world) return;
    const shape = chosen && chosen !== ONLINE ? world[countryCode(chosen)] : undefined;
    if (shape) {
      const [w, s, e, n] = mainBox(shape);
      const bounds = L.latLngBounds([s, w], [n, e]);
      map.flyToBounds(bounds, { maxZoom: 5, duration: 0.7, animate: !calm(), paddingTopLeft: [70, 90], paddingBottomRight: [70, wide() ? 90 : 190] });
    } else {
      map.flyTo(START, wide() ? 4 : 3, { duration: 0.7, animate: !calm() });
    }
  }, [map, world, chosen]);

  // Phones: the card of the chosen country comes to the middle, and the card in the middle chooses its country.
  const swiping = useRef<number>(0);
  useEffect(() => {
    const ul = cards.current;
    const at = places.findIndex(([c]) => c === chosen);
    const li = ul?.children[at] as HTMLElement | undefined;
    if (!ul || !li || !ul.clientWidth) return;
    const left = li.offsetLeft - (ul.clientWidth - li.clientWidth) / 2;
    if (Math.abs(ul.scrollLeft - left) > 8) ul.scrollTo({ left, behavior: calm() ? 'auto' : 'smooth' });
  }, [chosen, places]);
  const onSwipe = () => {
    window.clearTimeout(swiping.current);
    swiping.current = window.setTimeout(() => {
      const ul = cards.current;
      if (!ul) return;
      const middle = ul.scrollLeft + ul.clientWidth / 2;
      const at = [...ul.children].findIndex((li) => (li as HTMLElement).offsetLeft + (li as HTMLElement).clientWidth > middle);
      // The first card is there from the start; it chooses only after a swipe back to it.
      if (at >= 0 && places[at][0] !== chosen && (at > 0 || chosen)) choose(places[at][0]);
    }, 140);
  };

  if (error) return <ErrorState onRetry={reload} />;

  const name = (c: string) => (c === ONLINE ? tx.list.online : c);
  const mark = (c: string) => (c === ONLINE ? <Wifi className="h-7 w-7 text-brand-600" aria-hidden="true" /> : <span aria-hidden="true">{flag(c)}</span>);
  const zoomTo = (by: number) => map?.setZoom(map.getZoom() + by, { animate: !calm() });
  const list = (items: Opportunity[]) => (
    <RowList>
      {items.map((o) => (
        <OpportunityRow key={o.id} o={o} action={<SaveButton id={o.id} plain />} />
      ))}
    </RowList>
  );
  const control = 'flex h-11 w-11 items-center justify-center text-ink transition-colors hover:bg-slate-100';

  return (
    <div className="openly-map">
      <BrowseHeader sub={t.sub} compact />
      <div className="-mx-4 -mb-6 -mt-6 grid h-[calc(100dvh-9.75rem-var(--tabbar))] min-h-96 sm:-mx-6 sm:-mt-8 sm:h-[calc(100dvh-13.5rem-var(--tabbar))] lg:mx-0 lg:mb-0 lg:mt-0 lg:h-[calc(100dvh-16rem)] lg:min-h-[30rem] lg:grid-cols-[23rem_minmax(0,1fr)] lg:gap-5">
        {/* Wide screens: the countries, or what is open in the chosen one, stand next to the map. */}
        <section aria-label={t.countries} className="hidden min-h-0 flex-col lg:flex">
          {here ? (
            <>
              <button type="button" onClick={() => choose('')} className="mb-2 inline-flex min-h-10 items-center gap-1.5 self-start text-sm font-semibold text-brand-700 hover:underline">
                <ArrowLeft className="h-4 w-4" aria-hidden="true" />
                {t.back}
              </button>
              <h2 className="mb-3 flex items-center gap-2.5 text-xl font-bold">
                {mark(here[0])} {name(here[0])}
                <span className="text-base font-normal text-slate-600">{t.n(here[1].length)}</span>
              </h2>
              <div className="min-h-0 overflow-y-auto pb-2">{list(here[1])}</div>
            </>
          ) : (
            <ul className="card min-h-0 divide-y divide-line overflow-y-auto">
              {places.map(([c, items]) => (
                <li key={c}>
                  <button type="button" onClick={() => choose(c)} className="flex w-full items-center gap-3.5 px-4 py-3 text-left transition-colors hover:bg-slate-50">
                    <span className="flex w-8 justify-center text-2xl">{mark(c)}</span>
                    <span className="min-w-0 flex-1">
                      <span className="block font-semibold text-ink">{name(c)}</span>
                      <span className="block text-sm text-slate-600">
                        {t.n(items.length)}, <DaysLeft deadline={items[0].deadline} className="font-medium! lowercase" />
                      </span>
                    </span>
                    <ChevronRight className="h-5 w-5 text-slate-500" aria-hidden="true" />
                  </button>
                </li>
              ))}
              {opportunities && places.length === 0 && <li className="px-4 py-6 text-slate-600">{t.empty}</li>}
            </ul>
          )}
        </section>

        <div className="relative isolate overflow-hidden lg:rounded-2xl">
          <div ref={box} className="absolute inset-0 z-0" aria-label={tx.map.title} />
          {(!opportunities || !world) && (
            <div className="absolute inset-0 z-10 flex items-center justify-center">
              <Spinner label={tx.loading} />
            </div>
          )}

          <ul className="absolute inset-x-0 top-0 z-10 flex gap-2 overflow-x-auto p-3 [scrollbar-width:none] sm:px-6 lg:px-3">
            {(['', ...(Object.keys(KINDS) as Kind[]).filter((k) => used.has(k))] as const).map((k) => (
              <li key={k} className="shrink-0">
                <Chip
                  on={kind === k}
                  onClick={() => {
                    setKind(k);
                    choose('');
                  }}
                >
                  {k ? KINDS[k][lang] : t.all}
                </Chip>
              </li>
            ))}
          </ul>
          <div className="absolute right-3 top-18 z-10 divide-y divide-line overflow-hidden rounded-xl bg-white shadow-lift sm:right-6 lg:right-3">
            <button type="button" onClick={() => zoomTo(1)} aria-label={t.in} title={t.in} className={control}>
              <Plus className="h-5 w-5" aria-hidden="true" />
            </button>
            <button type="button" onClick={() => zoomTo(-1)} aria-label={t.out} title={t.out} className={control}>
              <Minus className="h-5 w-5" aria-hidden="true" />
            </button>
            <button
              type="button"
              onClick={() => {
                choose('');
                map?.flyTo(START, wide() ? 4 : 3, { duration: 0.7, animate: !calm() });
              }}
              aria-label={t.whole}
              title={t.whole}
              className={control}
            >
              <Maximize2 className="h-5 w-5" aria-hidden="true" />
            </button>
          </div>
          {note && (
            <p role="status" className="absolute inset-x-4 top-18 z-20 mx-auto w-fit rounded-xl bg-[#1a1a1a] px-4 py-2.5 text-sm text-[#fff]">
              {note}
            </p>
          )}

          {/* Phones and tablets: a card for each country; swiping goes from one to the next. */}
          <ul ref={cards} onScroll={onSwipe} className="absolute inset-x-0 bottom-0 z-10 flex snap-x snap-mandatory gap-2.5 overflow-x-auto px-[7%] pb-4 pt-2 [scrollbar-width:none] lg:hidden">
            {places.map(([c, items]) => (
              <li key={c} className="w-full max-w-sm shrink-0 snap-center">
                <button
                  type="button"
                  onClick={() => {
                    choose(c);
                    sheet.current?.showModal();
                  }}
                  className="flex w-full items-center gap-3.5 rounded-2xl bg-white p-3.5 text-left shadow-lift"
                >
                  <span className="flex w-10 shrink-0 justify-center text-3xl">{mark(c)}</span>
                  <span className="min-w-0 flex-1">
                    <span className="block truncate font-semibold text-ink">
                      {name(c)}, {t.n(items.length)}
                    </span>
                    <span className="block truncate text-sm text-slate-600">{items[0].title}</span>
                    <span className="block text-sm text-slate-600">
                      {items.length > 1 && !isOpenEnded(items[0].deadline) && `${t.first} `}
                      <DaysLeft deadline={items[0].deadline} className={items.length > 1 && !isOpenEnded(items[0].deadline) ? 'lowercase' : ''} />
                    </span>
                  </span>
                  <ChevronUp className="h-5 w-5 shrink-0 text-slate-500" aria-hidden="true" />
                </button>
              </li>
            ))}
            {opportunities && places.length === 0 && <li className="card w-full px-4 py-4 text-slate-700">{t.empty}</li>}
          </ul>
        </div>
      </div>

      <dialog
        ref={sheet}
        aria-label={here ? name(here[0]) : t.countries}
        onClick={(e) => e.target === e.currentTarget && sheet.current?.close()}
        className="m-0 mx-auto mt-auto max-h-[80dvh] w-full max-w-2xl animate-[sheet-up_0.2s_ease-out] rounded-t-2xl bg-paper p-0 text-slate-700 backdrop:bg-[#1a1a1a]/50 lg:hidden"
      >
        {here && (
          <div className="p-4 pb-[calc(1.25rem+env(safe-area-inset-bottom))]">
            <div className="mb-3 flex items-center justify-between gap-3">
              <h2 className="flex items-center gap-2.5 text-xl font-bold">
                {mark(here[0])} {name(here[0])}
              </h2>
              <button type="button" onClick={() => sheet.current?.close()} aria-label={tx.close} className="-mr-2 flex h-11 w-11 items-center justify-center rounded-full hover:bg-slate-200">
                <X className="h-5 w-5" aria-hidden="true" />
              </button>
            </div>
            {list(here[1])}
          </div>
        )}
      </dialog>
    </div>
  );
}
