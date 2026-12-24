// Programs/organisations Openly tracks. Used by the landing logo marquee and the app.
export interface Program {
  name: string;
  /** Logo in /public/logos, if we have one. */
  src?: string;
  href: string;
  /** Logo height classes for the landing marquee. */
  h: string;
  /** Glow colour behind the logo when magnified. */
  glow: string;
}

export const PROGRAMS: Program[] = [
  { name: 'Erasmus+', src: '/logos/erasmus-plus.svg', href: 'https://erasmus-plus.ec.europa.eu/', h: 'h-7 sm:h-9', glow: 'rgba(0, 51, 153, 0.35)' },
  { name: 'SALTO-Youth', src: '/logos/salto-youth.png', href: 'https://www.salto-youth.net/', h: 'h-10 sm:h-12', glow: 'rgba(0, 51, 153, 0.3)' },
  { name: 'European Solidarity Corps', src: '/logos/european-solidarity-corps.png', href: 'https://youth.europa.eu/solidarity_en', h: 'h-10 sm:h-12', glow: 'rgba(168, 30, 120, 0.3)' },
  { name: 'UN Volunteers', src: '/logos/un-volunteers.svg', href: 'https://www.unv.org/', h: 'h-6 sm:h-8', glow: 'rgba(0, 158, 219, 0.35)' },
  { name: 'ASAN Könüllüləri', src: '/logos/asan-volunteers.png', href: 'https://www.asanvolunteers.az/', h: 'h-14 sm:h-18', glow: 'rgba(232, 67, 147, 0.3)' },
  { name: 'European Youth Foundation', src: '/logos/european-youth-foundation.svg', href: 'https://www.coe.int/en/web/european-youth-foundation', h: 'h-11 sm:h-14', glow: 'rgba(52, 150, 70, 0.3)' },
  { name: 'Azərbaycan Qızıl Aypara Cəmiyyəti', src: '/logos/azerbaijan-red-crescent.svg', href: 'https://redcrescent.org.az/', h: 'h-12 sm:h-14', glow: 'rgba(220, 38, 38, 0.3)' },
  { name: 'IFRC', src: '/logos/ifrc.svg', href: 'https://www.ifrc.org/', h: 'h-11 sm:h-14', glow: 'rgba(220, 38, 38, 0.3)' },
  { name: 'UNICEF', src: '/logos/unicef.svg', href: 'https://www.unicef.org/', h: 'h-7 sm:h-9', glow: 'rgba(28, 171, 226, 0.35)' },
];

export const OTHER_PROGRAM = 'Digər';

// Official logos of organisations that post now and then, by the name used in the data. Taken from
// their own sites. Without a logo here the organisation's name is shown instead.
const MORE_LOGOS: Record<string, string> = {
  EU4Environment: '/logos/eu4environment.png',
  'Eastern Partnership': '/logos/european-union.png',
  'EU NEIGHBOURS east': '/logos/european-union.png',
  'St. Gallen Symposium': '/logos/st-gallen-symposium.png',
  'Hansen Leadership Institute': '/logos/hansen-leadership-institute.png',
  'Hamburg Sustainability Conference': '/logos/hamburg-sustainability-conference.png',
  'Melton Foundation': '/logos/melton-foundation.png',
  EPFL: '/logos/epfl.png',
  JINR: '/logos/jinr.png',
  'Qızıl Aypara': '/logos/azerbaijan-red-crescent.svg',
  // Programmes in Azerbaijan (src/content/local-programs.json).
  'Gənc DOST': '/logos/konullu-dost.png',
  'İnklüziv DOST': '/logos/konullu-dost.png',
  DigiDOST: '/logos/konullu-dost.png',
  TeleDOST: '/logos/konullu-dost.png',
  'Vergi könüllüləri': '/logos/state-tax-service.png',
  'Naxçıvan vergi könüllüləri': '/logos/state-tax-service.png',
  'Könüllü gömrükçü': '/logos/state-customs-committee.png',
  'Ədliyyə Könüllüləri': '/logos/ministry-of-justice-az.png',
  'IDEA Könüllüləri': '/logos/idea.png',
  'Könüllü TƏBİB': '/logos/tabib.png',
  'TTKF Könüllü Proqramı': '/logos/student-loan-fund.png',
  'ASAN TTKF könüllüləri': '/logos/student-loan-fund.png',
  'YARAT Könüllüləri': '/logos/yarat.png',
  'AFFA Könüllüləri': '/logos/affa.png',
  'Formula 1 könüllüləri': '/logos/azerbaijan-grand-prix.png',
  'Formula 1 marşalları': '/logos/azerbaijan-grand-prix.png',
  'Bakı Zooloji Parkı könüllüləri': '/logos/baku-zoo.png',
  'Gimnastika könüllüləri': '/logos/azerbaijan-gymnastics.png',
  'Gənclər və İdman Nazirliyi könüllüləri': '/logos/ministry-of-youth-az.png',
  'Metro könüllüləri': '/logos/baku-metro.png',
};

export function programLogo(name: string): string | undefined {
  return PROGRAMS.find((p) => p.name === name)?.src ?? MORE_LOGOS[name];
}
