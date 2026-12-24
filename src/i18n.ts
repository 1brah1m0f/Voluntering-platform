import { createContext, useContext } from 'react';
import { BRAND } from './config';

export type Lang = 'az' | 'en';

const az = {
  meta: {
    title: `${BRAND} | Gənclər üçün könüllülük, mübadilə və təlim proqramları`,
  },
  nav: {
    opportunities: 'Fürsətlər',
    map: 'Xəritə',
    chat: 'AI çat',
    local: 'Yerli proqramlar',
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
    title: 'Növbəti səfərin könüllülükdən başlasın',
    subtitle: 'Azərbaycandan qatıla biləcəyin mübadilə, təlim və könüllülük proqramları. Çoxunda xərcləri proqram ödəyir.',
    searchLabel: 'Proqram axtar',
    searchPh: 'Ölkə, mövzu və ya proqram',
    searchBtn: 'Axtar',
    quick: ['Mübadilə', 'Təlim', 'Könüllülük', 'Onlayn'],
  },
  journey: {
    title: 'Bakıdan hara?',
    sub: 'İndi müraciət qəbul edən ölkələr. Aşağı sürüşdür, marşrutlara bax.',
    count: (n: number) => `${n} fürsət`,
    all: 'Tam xəritəni aç',
    baku: 'Bakı',
    alt: (list: string) => `Bakıdan açıq proqram olan ölkələrə marşrutlar: ${list}`,
  },
  topics: { title: 'Mövzuya görə seç' },
  open: {
    title: 'Müraciət vaxtı yaxınlaşanlar',
    count: (n: number) => `Cəmi ${n} açıq fürsət var, ən yaxın son tarixdən başlayaraq`,
    all: (n: number) => `${n} fürsətin hamısına bax`,
    browse: 'Bütün fürsətlərə bax',
    empty: 'Hazırda açıq fürsət yoxdur. Yeniləri hər gün yoxlanılır.',
    loading: 'Yüklənir',
  },
  local: {
    title: 'Azərbaycanda könüllü ol',
    subtitle: 'Səfərə çıxmadan başla: bu proqramlar indi könüllü qəbul edir.',
    all: 'Yerli proqramların hamısı',
  },
  types: {
    title: 'Hansı proqram sənə uyğundur?',
    subtitle: 'Müddətinə, yaşına və xərclərinə görə müqayisə et.',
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
    title: 'Necə işləyir',
    statement: 'Müraciəti özün edirsən. Son tarixləri, sənədləri və cavabları Openly yadda saxlayır.',
    subtitle: 'Fürsətlərə hesabsız da baxa bilərsən.',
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
    map: 'Map',
    chat: 'AI chat',
    local: 'In Azerbaijan',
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
    title: 'Let volunteering take you somewhere new',
    subtitle: 'Exchanges, training courses and volunteering you can join from Azerbaijan. Most of them cover your costs.',
    searchLabel: 'Search programmes',
    searchPh: 'Country, topic or programme',
    searchBtn: 'Search',
    quick: ['Exchanges', 'Training', 'Volunteering', 'Online'],
  },
  journey: {
    title: 'Where to from Baku?',
    sub: 'Countries taking applications right now. Scroll to follow the routes.',
    count: (n: number) => (n === 1 ? '1 opportunity' : `${n} opportunities`),
    all: 'Open the full map',
    baku: 'Baku',
    alt: (list: string) => `Routes from Baku to countries with open programmes: ${list}`,
  },
  topics: { title: 'Pick a topic' },
  open: {
    title: 'Closing soonest',
    count: (n: number) => `${n} open opportunities, soonest deadline first`,
    all: (n: number) => `See all ${n} opportunities`,
    browse: 'See all opportunities',
    empty: 'Nothing is open right now. We check for new ones every day.',
    loading: 'Loading',
  },
  local: {
    title: 'Volunteer in Azerbaijan',
    subtitle: 'Start without travelling: these programmes take volunteers now.',
    all: 'All local programmes',
  },
  types: {
    title: 'Which programme fits you?',
    subtitle: 'Compare them by length, age and costs.',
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
    title: 'How it works',
    statement: 'You send the application. Openly remembers the deadlines, the documents and the answers.',
    subtitle: 'You can browse without an account too.',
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
