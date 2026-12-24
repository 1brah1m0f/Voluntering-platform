import { useMemo } from 'react';
import { projection, useWorld, type Box } from '../lib/world';

/** From Portugal to the Caspian, where most openings are. */
export const EUROPE: Box = [-11, 34, 52, 61];

/** A still map: `marks` are countries by ISO code with their colour. Pins are drawn over it by `pins`. */
export function WorldMap({ marks, box = EUROPE, w = 640, h = 280, pins = [], label, className = '' }: {
  marks: Record<string, string>;
  box?: Box;
  w?: number;
  h?: number;
  pins?: { lat: number; lng: number; text: string }[];
  label: string;
  className?: string;
}) {
  const world = useWorld();
  const drawn = useMemo(() => {
    if (!world) return null;
    const { path, at } = projection(box, w, h, true);
    return { at, paths: Object.entries(world).map(([code, s]) => ({ code, d: path(s) })).filter((p) => p.d) };
  }, [world, box, w, h]);
  return (
    <svg viewBox={`0 0 ${w} ${h}`} preserveAspectRatio="xMidYMid slice" role="img" aria-label={label} className={`block w-full bg-(--sea) ${className}`} style={{ aspectRatio: `${w} / ${h}` }}>
      {drawn?.paths.map(({ code, d }) => (
        <path key={code} d={d} fill={marks[code] ?? 'var(--land)'} stroke="var(--border-subtle)" strokeWidth="0.7" />
      ))}
      {drawn &&
        pins.map((p) => {
          const [x, y] = drawn.at(p.lng, p.lat);
          const width = 20 + p.text.length * 8;
          return (
            <g key={`${p.lat} ${p.lng}`} transform={`translate(${x} ${y})`}>
              <rect x={-width / 2} y={-13} width={width} height={26} rx={13} fill="var(--surface-card)" stroke="var(--border-subtle)" />
              <text textAnchor="middle" y={5} fontSize="14" fontWeight="600" fill="var(--text-primary)">
                {p.text}
              </text>
            </g>
          );
        })}
    </svg>
  );
}
