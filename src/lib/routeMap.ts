import { useEffect, useState } from 'react';

export type RouteMap = typeof import('../content/routeMap');

let loaded: RouteMap | null = null;
let loading: Promise<RouteMap> | null = null;

/** The map outlines. They load once, after the page itself, and are shared by everything that draws them. */
export function useRouteMap(): RouteMap | null {
  const [map, setMap] = useState(loaded);
  useEffect(() => {
    if (map) return;
    let live = true;
    loading ??= import('../content/routeMap');
    loading.then(
      (m) => {
        loaded = m;
        if (live) setMap(m);
      },
      (err) => {
        loading = null; // offline: the next page tries again
        console.error('[map] failed to load', err);
      },
    );
    return () => {
      live = false;
    };
  }, [map]);
  return map;
}
