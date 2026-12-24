import { useEffect, useState } from 'react';
// The shapes are the app's (made by mobile/tool/world.mjs from Natural Earth). Our own file, so the
// maps ask no other site for anything. Loaded only when a map is shown.
import worldUrl from '../../mobile/assets/world.json?url';

/** One country: each part is its outline, then the holes in it; a ring is lng, lat, lng, lat… in hundredths of a degree. */
export type Shape = { name: string; parts: number[][][] };
export type World = Record<string, Shape>;
/** west, south, east, north */
export type Box = [number, number, number, number];

let loading: Promise<World> | undefined;
export function loadWorld(): Promise<World> {
  loading ??= fetch(worldUrl).then((r) => {
    if (!r.ok) throw new Error(`world.json: ${r.status}`);
    return r.json() as Promise<World>;
  });
  loading.catch(() => (loading = undefined));
  return loading;
}

export function useWorld(): World | null {
  const [world, setWorld] = useState<World | null>(null);
  useEffect(() => {
    let live = true;
    loadWorld().then((w) => live && setWorld(w), (err) => console.error('[world] shapes failed', err));
    return () => {
      live = false;
    };
  }, []);
  return world;
}

function ringBox(ring: number[]): Box {
  const b: Box = [180, 90, -180, -90];
  for (let i = 0; i < ring.length; i += 2) {
    const [x, y] = [ring[i] / 100, ring[i + 1] / 100];
    if (x < b[0]) b[0] = x;
    if (x > b[2]) b[2] = x;
    if (y < b[1]) b[1] = y;
    if (y > b[3]) b[3] = y;
  }
  return b;
}
const area = (b: Box) => (b[2] - b[0]) * (b[3] - b[1]);
const touch = (a: Box, b: Box) => a[0] <= b[2] && a[2] >= b[0] && a[1] <= b[3] && a[3] >= b[1];

/** The largest part of a country, without far islands and overseas lands. */
export function mainBox(s: Shape): Box {
  return s.parts.map((p) => ringBox(p[0])).reduce((a, b) => (area(b) > area(a) ? b : a));
}

/** The largest part and what lies next to it, for drawing the country alone. */
export function mainland(s: Shape): Shape {
  const main = mainBox(s);
  return { ...s, parts: s.parts.filter((p) => touch(ringBox(p[0]), main)) };
}

export function around(boxes: Box[], pad: [number, number] = [4, 3]): Box {
  return [
    Math.min(...boxes.map((b) => b[0])) - pad[0], Math.min(...boxes.map((b) => b[1])) - pad[1],
    Math.max(...boxes.map((b) => b[2])) + pad[0], Math.max(...boxes.map((b) => b[3])) + pad[1],
  ];
}

const mercator = (lat: number) => (Math.log(Math.tan(Math.PI / 4 + (Math.max(-84, Math.min(84, lat)) * Math.PI) / 360)) * 180) / Math.PI;

/** Fits a part of the world into w × h; `cover` fills all of it, otherwise all of the box is seen. */
export function projection(box: Box, w: number, h: number, cover = false) {
  const [top, bottom] = [mercator(box[3]), mercator(box[1])];
  const [sx, sy] = [w / (box[2] - box[0]), h / (top - bottom)];
  const k = cover ? Math.max(sx, sy) : Math.min(sx, sy);
  const [dx, dy] = [(w - (box[2] - box[0]) * k) / 2, (h - (top - bottom) * k) / 2];
  const at = (lng: number, lat: number): [number, number] => [(lng - box[0]) * k + dx, (top - mercator(lat)) * k + dy];
  /** SVG path of the country; empty when it lies outside the frame. */
  const path = (s: Shape) => {
    let d = '';
    for (const part of s.parts) {
      const b = ringBox(part[0]);
      const [[x0, y1], [x1, y0]] = [at(b[0], b[1]), at(b[2], b[3])];
      if (x1 < 0 || x0 > w || y1 < 0 || y0 > h || (x1 - x0 < 0.7 && y1 - y0 < 0.7)) continue;
      for (const ring of part) {
        for (let i = 0; i < ring.length; i += 2) {
          const [x, y] = at(ring[i] / 100, ring[i + 1] / 100);
          d += `${i ? 'L' : 'M'}${x.toFixed(1)} ${y.toFixed(1)}`;
        }
        d += 'Z';
      }
    }
    return d;
  };
  return { at, path };
}
