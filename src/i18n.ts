import { createContext, useContext } from 'react';
import { BRAND } from './config';

export type Lang = 'az' | 'en';

const az = {
  meta: {
    title: `${BRAND} | Gənclər üçün könüllülük, mübadilə və təlim proqramları`,
  },
  nav: {
    opportunities: 'Fürsətlər',
    guides: 'Bələdçilər',
    calendar: 'Son tarixlər təqvimi',
    cta: 'Qeydiyyat',
    login: 'Daxil ol',
    menu: 'Menyu',
    skip: 'Əsas məzmuna keç',
    language: 'Dil',
    theme: 'Görünüş',
    light: 'İşıqlı',
    dark: 'Tünd',
  },
  hero: {
    title: 'Könüllülük proqramını tap, vaxtında müraciət et',
    subtitle: 'Azərbaycandan qatıla biləcəyin mübadilə, təlim və könüllülük proqramları bir siyahıda. Çoxunda yol, yaşayış və yeməyi proqram ödəyir.',
    searchLabel: 'Proqram axtar',
    searchPh: 'Ölkə, mövzu və ya proqram',
    searchBtn: 'Axtar',
    quick: [
      { label: 'Xərcləri ödənilən', to: '/app?funded=1' },
      { label: 'Bu həftə bitən', to: '/app?soon=1' },
      { label: 'Gənclər mübadiləsi', to: '/app?kind=youth_exchange' },
      { label: 'Evdən, onlayn', to: '/app?country=__online__' },
    ],
  },
  open: {
    title: 'Müraciət vaxtı yaxınlaşanlar',
    count: (n: number) => `Cəmi ${n} açıq fürsət`,
    all: (n: number) => `${n} fürsətin hamısına bax`,
    browse: 'Bütün fürsətlərə bax',
    empty: 'Hazırda açıq fürsət yoxdur. Yeniləri hər gün yoxlanılır.',
    loading: 'Yüklənir',
  },
  types: {
    title: 'Hansı proqram sənə uyğundur?',
    subtitle: 'Dörd əsas növ var. Müddətinə, yaşına və xərclərinə görə müqayisə et.',
    labels: { length: 'Müddət', age: 'Yaş', costs: 'Xərclər' },
    items: [
      {
        title: 'Gənclər mübadiləsi',
        text: 'Bir neçə ölkədən gənclər birlikdə yaşayır və bir mövzu üzərində işləyir.',
        length: '5–21 gün',
        age: '13–30',
        costs: 'Adətən ödənilir',
        link: 'Necə müraciət olunur',
      },
      {
        title: 'Təlim kursu',
        text: 'Könüllülər və gənclərlə işləyənlər üçün başqa ölkədə qısa təlim.',
        length: 'Bir neçə gün',
        age: 'Adətən 18+',
        costs: 'Adətən ödənilir',
        link: 'SALTO-Youth haqqında',
      },
      {
        title: 'Uzunmüddətli könüllülük',
        text: 'Başqa ölkədə bir təşkilatda könüllü işləyirsən, aylıq cib pulu da alırsan.',
        length: '2–12 ay',
        age: '18–30',
        costs: 'Ödənilir',
        link: 'Həmrəylik Korpusu haqqında',
      },
      {
        title: 'Onlayn könüllülük',
        text: 'Evdən çıxmadan BMT və digər təşkilatların layihələrinə kömək edirsən.',
        length: 'Layihədən asılı',
        age: 'Adətən 18+',
        costs: 'Xərc yoxdur',
        link: 'BMT Könüllüləri haqqında',
      },
    ],
    note: 'Hər fürsətin öz şərtləri var. Dəqiq şərtlər rəsmi səhifədədir, linkini hər fürsətdə veririk.',
  },
  how: {
    title: 'Hesab yaratsan',
    subtitle: 'Fürsətlərə hesabsız da baxa bilərsən. Pulsuz hesab müraciətlərini izləmək üçündür.',
    cta: 'Pulsuz hesab yarat',
    steps: [
      { title: 'Bəyəndiyini saxla', text: 'Son tarixə 7, 3 və 1 gün qalanda e-poçtla xatırladırıq.' },
      { title: 'Müraciətə hazırlaş', text: 'CV, motivasiya məktubu və sənədlər üçün hazır siyahı var. AI köməkçi məktubunu yoxlayır.' },
      { title: 'Rəsmi səhifədə müraciət et', text: 'Müraciəti özün göndərirsən, nəticəni burada qeyd edirsən: müraciət edilib, qəbul olunub.' },
    ],
  },
  faq: {
    title: 'Suallar',
    items: [
      {
        q: `${BRAND} pulsuzdur?`,
        a: 'Bəli, hamısı pulsuzdur. AI köməkçidən gündə 10 dəfə istifadə etmək olar, limit hər gün yenilənir.',
      },
      {
        q: 'Mənim yerimə müraciət edirsiniz?',
        a: 'Xeyr. Müraciəti rəsmi səhifədə özün edirsən, linkini biz veririk. Gənclər mübadiləsinə adətən Azərbaycandakı göndərən təşkilat vasitəsilə müraciət olunur. Belə fürsətlərdə təşkilatın adını və əlaqəsini göstəririk.',
      },
      {
        q: 'Hansı proqramlar var?',
        a: 'Erasmus+ gənclər mübadilələri, SALTO-Youth təlimləri, Avropa Həmrəylik Korpusu, BMT Könüllüləri və yerli könüllülük proqramları.',
      },
      {
        q: 'E-poçtumla nə edirsiniz?',
        a: 'Yalnız fürsətlər və xatırlatmalar göndəririk, heç kimə ötürmürük. Bildirişləri Profil, Parametrlər bölməsində söndürmək olar.',
      },
    ],
  },
  sources: 'Elanları bu təşkilatların rəsmi səhifələrindən götürürük',
  installApp: {
    titlePhone: 'Openly-ni telefonuna yüklə',
    titleDesktop: 'Openly-ni kompüterinə yüklə',
    text: 'Fürsətləri və son tarixləri tətbiq kimi aç.',
    install: 'Yüklə',
    later: 'Sonra',
    close: 'Bağla',
    iosText: 'App Store lazım deyil, ana ekranına əlavə etmək kifayətdir.',
    iosHow: 'Necə yükləmək olar?',
  },
  footer: {
    tagline: 'Azərbaycan gəncləri üçün könüllülük, mübadilə və təlim proqramları.',
    disclaimer: `${BRAND} Erasmus+, SALTO-Youth, ESC və ya BMT ilə rəsmi əlaqəli deyil. Proqram adları sahiblərinə məxsusdur.`,
  },
};

export type Dict = typeof az;

const en: Dict = {
  meta: {
    title: `${BRAND} | Volunteering, exchange and training programmes for young people`,
  },
  nav: {
    opportunities: 'Opportunities',
    guides: 'Guides',
    calendar: 'Deadline calendar',
    cta: 'Sign up',
    login: 'Log in',
    menu: 'Menu',
    skip: 'Skip to main content',
    language: 'Language',
    theme: 'Appearance',
    light: 'Light',
    dark: 'Dark',
  },
  hero: {
    title: 'Find a volunteering programme and apply on time',
    subtitle: 'Exchanges, training courses and volunteering you can join from Azerbaijan, in one list. Most of them pay for travel, accommodation and food.',
    searchLabel: 'Search programmes',
    searchPh: 'Country, topic or programme',
    searchBtn: 'Search',
    quick: [
      { label: 'Costs covered', to: '/app?funded=1' },
      { label: 'Closing this week', to: '/app?soon=1' },
      { label: 'Youth exchanges', to: '/app?kind=youth_exchange' },
      { label: 'From home, online', to: '/app?country=__online__' },
    ],
  },
  open: {
    title: 'Closing soonest',
    count: (n: number) => `${n} open opportunities in total`,
    all: (n: number) => `See all ${n} opportunities`,
    browse: 'See all opportunities',
    empty: 'Nothing is open right now. We check for new ones every day.',
    loading: 'Loading',
  },
  types: {
    title: 'Which programme fits you?',
    subtitle: 'There are four main kinds. Compare them by length, age and costs.',
    labels: { length: 'Length', age: 'Age', costs: 'Costs' },
    items: [
      {
        title: 'Youth exchange',
        text: 'Young people from several countries live together and work on one topic.',
        length: '5–21 days',
        age: '13–30',
        costs: 'Usually covered',
        link: 'How to apply',
      },
      {
        title: 'Training course',
        text: 'A short course abroad for volunteers and people who work with youth.',
        length: 'A few days',
        age: 'Usually 18+',
        costs: 'Usually covered',
        link: 'About SALTO-Youth',
      },
      {
        title: 'Long-term volunteering',
        text: 'You volunteer with an organisation abroad and get monthly pocket money.',
        length: '2–12 months',
        age: '18–30',
        costs: 'Covered',
        link: 'About the Solidarity Corps',
      },
      {
        title: 'Online volunteering',
        text: 'You help projects of the UN and other organisations from home.',
        length: 'Depends on project',
        age: 'Usually 18+',
        costs: 'No costs',
        link: 'About UN Volunteers',
      },
    ],
    note: 'Every opportunity has its own rules. The exact ones are on the official page, linked from each opportunity.',
  },
  how: {
    title: 'What an account adds',
    subtitle: 'You can browse without one. A free account is for keeping track of your applications.',
    cta: 'Create a free account',
    steps: [
      { title: 'Save the ones you like', text: 'We email you 7, 3 and 1 days before the deadline.' },
      { title: 'Get ready to apply', text: 'There is a checklist for your CV, motivation letter and documents. The AI assistant reviews your letter.' },
      { title: 'Apply on the official page', text: 'You send the application yourself, then record the result here: applied, accepted.' },
    ],
  },
  faq: {
    title: 'Questions',
    items: [
      {
        q: `Is ${BRAND} free?`,
        a: 'Yes, all of it. The AI assistant can be used 10 times a day, and the limit resets every day.',
      },
      {
        q: 'Do you apply on my behalf?',
        a: 'No. You apply yourself on the official page, which we link. Youth exchanges usually go through a sending organisation in Azerbaijan. For those we show its name and contact.',
      },
      {
        q: 'Which programmes are listed?',
        a: 'Erasmus+ youth exchanges, SALTO-Youth training courses, the European Solidarity Corps, UN Volunteers and local volunteering programmes.',
      },
      {
        q: 'What do you do with my email?',
        a: 'We only send opportunities and reminders, and never share it. You can turn emails off under Profile, Settings.',
      },
    ],
  },
  sources: 'We take calls from the official pages of these organisations',
  installApp: {
    titlePhone: 'Install Openly on your phone',
    titleDesktop: 'Install Openly on your computer',
    text: 'Open opportunities and deadlines like an app.',
    install: 'Install',
    later: 'Later',
    close: 'Close',
    iosText: 'No App Store needed, just add it to your home screen.',
    iosHow: 'How to install',
  },
  footer: {
    tagline: 'Volunteering, exchange and training programmes for young people in Azerbaijan.',
    disclaimer: `${BRAND} is not officially affiliated with Erasmus+, SALTO-Youth, ESC or the UN. Programme names belong to their owners.`,
  },
};

export const dictionaries: Record<Lang, Dict> = { az, en };

export const LangContext = createContext<{ lang: Lang; t: Dict; setLang: (l: Lang) => void }>({
  lang: 'az',
  t: az,
  setLang: () => {},
});

export const useLang = () => useContext(LangContext);
