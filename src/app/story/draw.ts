import { localProgramByName, type LocalProgram } from '../../content/local';
import type { Lang } from '../../i18n';
import { programLogo } from '../../lib/programs';
import { around, loadWorld, mainBox, mainland, projection } from '../../lib/world';
import { inPlace } from '../chat/templates';
import { countryCode } from '../personal';
import { KINDS } from '../taxonomy';
import type { Opportunity } from '../types';
import { OPEN_ENDED, dayMonth, daysUntil, formatRange, isOpenEnded } from '../util';

/** Colours of a picture. They don't follow the site's theme: others see them. */
export const LOOKS = {
  blue: { name: { az: 'Mavi', en: 'Blue' }, paper: '#003b95', shape: '#0b4db3', ink: '#ffffff', soft: '#c9dcfa', accent: '#ffb700', onAccent: '#1a1a1a' },
  white: { name: { az: 'Ağ', en: 'White' }, paper: '#f7f8fa', shape: '#e3eaf4', ink: '#14252b', soft: '#52606b', accent: '#006ce4', onAccent: '#ffffff' },
  yellow: { name: { az: 'Sarı', en: 'Yellow' }, paper: '#ffb700', shape: '#ffc533', ink: '#1a1a1a', soft: '#54410a', accent: '#003b95', onAccent: '#ffffff' },
};
export type Look = keyof typeof LOOKS;

/** What one picture says. */
export interface Story {
  id: string;
  /** In the list of pictures to choose from. */
  name: string;
  headline: string;
  /** Small, above the headline. */
  lead?: string;
  /** A number larger than everything. */
  big?: string;
  text?: string;
  facts?: string[];
  /** Drawn behind the text. */
  country?: string;
  /** Shown on a map of their own. */
  countries?: string[];
  program?: string;
  /** On the coloured label. */
  label?: string;
  /** Copied for the link sticker. */
  link: string;
}

const until = (deadline: string, lang: Lang) =>
  isOpenEnded(deadline) ? (lang === 'az' ? 'Daimi qəbul' : 'Always open') : `${lang === 'az' ? 'Son tarix' : 'Apply by'} ${dayMonth(deadline, lang).join(' ')}`;

/** Everything that can be said about an opportunity. */
export function storiesAbout(o: Opportunity, lang: Lang): Story[] {
  const az = lang === 'az';
  const place = o.is_online ? (az ? 'Onlayn' : 'Online') : [o.city, o.country].filter(Boolean).join(', ');
  const trip = formatRange(o.start_date, o.end_date, lang);
  const facts = [place, trip, o.costs === 'full' ? (az ? 'Xərclər tam qarşılanır' : 'Costs fully covered') : ''].filter(Boolean);
  const base = { country: o.is_online ? '' : o.country, program: o.program, link: `${window.location.origin}/o/${o.id}` };
  const days = o.start_date ? daysUntil(o.start_date) : -1;
  const where = o.is_online || !o.country ? '' : inPlace(o.country, lang);
  // The title of a local one is a call, "ASAN könüllüsü ol": odd after "Müraciət etdim".
  const what = localProgramByName(o.program)?.name ?? o.title;
  return [
    ...(daysUntil(o.deadline) >= 0
      ? [{ ...base, id: 'open', name: az ? 'Bu proqram var' : 'This is open', lead: KINDS[o.kind][lang], headline: o.title, facts, label: until(o.deadline, lang) }]
      : []),
    { ...base, id: 'applied', name: az ? 'Müraciət etdim' : 'I applied', headline: az ? 'Müraciət etdim' : 'I applied', text: what, facts: facts.slice(0, 2) },
    { ...base, id: 'accepted', name: az ? 'Qəbul olundum' : 'I got in', headline: az ? 'Qəbul olundum!' : 'I got in!', text: what, facts: facts.slice(0, 2) },
    ...(days > 0 && where
      ? [{ ...base, id: 'going', name: az ? 'Gedirəm' : 'I’m going', big: String(days), headline: az ? `gün sonra ${where}${where.endsWith('a') ? 'yam' : 'yəm'}` : `days and I’ll be ${where}`, text: o.title, facts: [trip] }]
      : []),
  ];
}

/** The same about a local programme: people also get into one that has no opening here. */
export function storiesAboutProgram(p: LocalProgram, open: boolean, lang: Lang): Story[] {
  const az = lang === 'az';
  const facts = [p.online ? (az ? 'Onlayn' : 'Online') : [p.city, 'Azərbaycan'].filter(Boolean).join(', ')];
  const base = { country: p.online ? '' : 'Azərbaycan', program: p.name, facts, link: `${window.location.origin}/programs/${p.id}` };
  return [
    ...(open ? [{ ...base, id: 'open', name: az ? 'Bu proqram var' : 'This is open', lead: KINDS.volunteering[lang], headline: p.name, text: p.tagline, label: until(p.deadline ?? OPEN_ENDED, lang) }] : []),
    { ...base, id: 'applied', name: az ? 'Müraciət etdim' : 'I applied', headline: az ? 'Müraciət etdim' : 'I applied', text: p.name },
    { ...base, id: 'accepted', name: az ? 'Qəbul olundum' : 'I got in', headline: az ? 'Qəbul olundum!' : 'I got in!', text: p.name },
  ];
}

const W = 360;
const H = 640;
export const SCALE = 3;

const image = (src: string) =>
  new Promise<HTMLImageElement>((resolve, reject) => {
    const i = new Image();
    i.onload = () => resolve(i);
    i.onerror = () => reject(new Error(`image ${src}`));
    i.src = src;
  });

function wrap(c: CanvasRenderingContext2D, text: string, width: number, max: number): string[] {
  const lines: string[] = [];
  let line = '';
  for (const word of text.split(/\s+/)) {
    const next = line ? `${line} ${word}` : word;
    if (line && c.measureText(next).width > width) {
      lines.push(line);
      line = word;
    } else line = next;
  }
  if (line) lines.push(line);
  if (lines.length <= max) return lines;
  let last = `${lines[max - 1]}…`;
  while (c.measureText(last).width > width) last = `${last.slice(0, -2)}…`;
  return [...lines.slice(0, max - 1), last];
}

/** Draws the picture, 1080 × 1920. Instagram covers the top and the bottom with its own buttons, so nothing important is there. */
export async function drawStory(canvas: HTMLCanvasElement, s: Story, look: Look) {
  const l = LOOKS[look];
  const font = (size: number, weight: number) => `${weight} ${size}px 'Onest Variable', sans-serif`;
  const logoSrc = s.program ? programLogo(s.program) : undefined;
  const [world, brand, logo] = await Promise.all([
    s.country || s.countries ? loadWorld().catch(() => null) : null,
    image(look === 'blue' ? '/brand/openly-logo-white.svg' : '/brand/openly-logo.svg'),
    logoSrc ? image(logoSrc).catch(() => null) : null,
    ...[500, 600, 700].map((w) => document.fonts.load(font(20, w), 'Aəğşıİ')),
  ]);
  canvas.width = W * SCALE;
  canvas.height = H * SCALE;
  const c = canvas.getContext('2d')!;
  c.scale(SCALE, SCALE);
  c.fillStyle = l.paper;
  c.fillRect(0, 0, W, H);

  const shape = world?.[countryCode(s.country ?? '')];
  if (s.country && shape) {
    const alone = mainland(shape);
    const { path } = projection(mainBox(alone), 380, 400);
    c.save();
    c.translate(40, 60);
    c.fillStyle = l.shape;
    c.fill(new Path2D(path(alone)), 'evenodd');
    c.restore();
  }

  const [left, width, bottom] = [28, W - 56, H - 88];
  c.drawImage(brand, left, 78, (28 * brand.width) / brand.height, 28);

  // From the bottom up: the row with the logo, then everything above it.
  c.textBaseline = 'alphabetic';
  c.fillStyle = l.ink;
  c.font = font(16, 600);
  const site = 'openlyapply.com';
  c.fillText(site, W - 28 - c.measureText(site).width, bottom - 16);
  if (logo) {
    const k = Math.min(28 / logo.height, 130 / logo.width);
    const [w, h] = [logo.width * k, logo.height * k];
    c.fillStyle = '#ffffff';
    c.beginPath();
    c.roundRect(left, bottom - 44, w + 20, 44, 10);
    c.fill();
    c.drawImage(logo, left + 10, bottom - 22 - h / 2, w, h);
  }

  let y = bottom - 44 - 30;
  if (s.label) {
    c.font = font(18, 700);
    const w = c.measureText(s.label).width;
    c.fillStyle = l.accent;
    c.beginPath();
    c.roundRect(left, y - 40, w + 30, 40, 12);
    c.fill();
    c.fillStyle = l.onAccent;
    c.fillText(s.label, left + 15, y - 14);
    y -= 40 + 20;
  }
  /** Writes the text so that it ends at y, and moves y above it. */
  const block = (text: string, size: number, weight: number, color: string, line: number, max: number, spacing = 0) => {
    c.font = font(size, weight);
    c.letterSpacing = `${spacing}px`;
    c.fillStyle = color;
    const lines = wrap(c, text, width, max);
    lines.forEach((t, i) => c.fillText(t, left, y - (lines.length - 1 - i) * size * line - size * (line / 2 - 0.36)));
    c.letterSpacing = '0px';
    y -= lines.length * size * line;
  };
  for (const f of [...(s.facts ?? [])].reverse()) {
    block(f, 16, 500, l.soft, 1.35, 2);
    y -= 3;
  }
  if (s.facts?.length) y -= 11;
  if (s.text) {
    block(s.text, 18, 500, l.ink, 1.35, 4);
    y -= 12;
  }
  const n = s.headline.length;
  block(s.headline, s.big ? 30 : n <= 16 ? 46 : n <= 40 ? 36 : n <= 70 ? 30 : 25, 700, l.ink, 1.14, 6, -0.6);
  if (s.big) {
    y -= 6;
    block(s.big, s.countries ? 92 : 132, 700, l.accent, 0.95, 1, s.countries ? -4 : -6);
  }
  if (s.lead) {
    y -= 8;
    block(s.lead, 17, 600, l.soft, 1.2, 1);
  }

  if (s.countries?.length && world) {
    const codes = s.countries.map(countryCode);
    const box = around([...codes, 'AZ'].filter((k) => world[k]).map((k) => mainBox(world[k])));
    const [top, h] = [124, y - 18 - 124];
    const { path } = projection(box, width, h);
    c.save();
    c.beginPath();
    c.roundRect(left, top, width, h, 18);
    c.clip();
    c.translate(left, top);
    for (const [code, x] of Object.entries(world)) {
      const p = new Path2D(path(x));
      c.fillStyle = codes.includes(code) ? l.accent : l.shape;
      c.fill(p, 'evenodd');
      c.strokeStyle = l.paper;
      c.lineWidth = 0.8;
      c.stroke(p);
    }
    c.restore();
  }
}
