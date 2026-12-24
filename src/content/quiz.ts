// "Sən hansı könüllüsən?": five questions, five types. The site shows it at /test, and the app copies
// it (mobile/tool/content.mjs). The n-th answer of every question stands for the n-th type.
export type QuizType = {
  id: 'explorer' | 'maker' | 'learner' | 'leader' | 'digital';
  name: string;
  /** For the shared picture. */
  line: string;
  text: string;
  /** What openings of this type look like (taxonomy.ts). */
  kinds: string[];
  topics: string[];
};

export const QUIZ_TITLE = 'Sən hansı könüllüsən?';

export const QUIZ_TYPES: QuizType[] = [
  {
    id: 'explorer', name: 'Kəşfçi', line: 'Yeni ölkə, yeni dostlar',
    text: 'Yol səni qorxutmur, darıxmaq qorxudur. Tanımadığın adamlarla bir həftəyə dost olursan. Sənə başqa ölkədən olan qruplarla keçən mübadilələr yaraşır.',
    kinds: ['youth_exchange'], topics: ['culture_arts', 'peace', 'sports'],
  },
  {
    id: 'maker', name: 'Qurucu', line: 'Danışmır, edir',
    text: 'Nəticəsi gözlə görünən iş sənə güc verir. Əlini işə vuranda rahat olursan. Sənə yerində kömək edilən könüllülük layihələri yaraşır.',
    kinds: ['volunteering'], topics: ['environment', 'inclusion', 'health'],
  },
  {
    id: 'learner', name: 'Öyrənən', line: 'Hər yerdən bir bacarıqla qayıdır',
    text: 'Sualın çoxdur, dəftərin doludur. Səfərin yarısı sənin üçün öyrəndiklərindir. Sənə təlim kursları yaraşır.',
    kinds: ['training'], topics: ['education', 'entrepreneurship', 'digital'],
  },
  {
    id: 'leader', name: 'Lider', line: 'Fikrini deyir, insanları yığır',
    text: 'Hamı susanda ilk sən danışırsan. İnsanları bir masanın ətrafına yığmaq səndə alınır. Sənə seminarlar, konfranslar və liderlik proqramları yaraşır.',
    kinds: ['seminar', 'other'], topics: ['human_rights', 'peace', 'entrepreneurship'],
  },
  {
    id: 'digital', name: 'Rəqəmsal', line: 'Noutbuku varsa, sərhədi yoxdur',
    text: 'Kömək etmək üçün təyyarəyə minmək şərt deyil. Tərcümə, dizayn, kod: işini evdən də görürsən. Sənə onlayn könüllülük yaraşır.',
    kinds: ['online'], topics: ['digital', 'education'],
  },
];

export const QUIZ_QUESTIONS: { question: string; answers: [string, string, string, string, string] }[] = [
  {
    question: 'Bir həftən boşaldı. Nə edirsən?',
    answers: ['Getmədiyim bir şəhərə gedirəm', 'Kiməsə real kömək edirəm', 'Çoxdan istədiyim kursu keçirəm', 'Dostları yığıb plan qururam', 'Evdə maraqlı bir layihəyə başlayıram'],
  },
  {
    question: 'Qrupda adətən sən kimsən?',
    answers: ['Hamını tanış edən', 'Səssizcə işi bitirən', 'Çox sual verən', 'Fikri irəli sürən', 'Hər şeyi cədvələ salan'],
  },
  {
    question: 'Proqramdan nə ilə qayıtmaq istəyirsən?',
    answers: ['Yeni dostlarla', 'Düzəltdiyim bir şeylə', 'Dolu qeyd dəftəri ilə', 'Öz layihəmin ideyası ilə', 'Qayıtmaq lazım deyil, evdəyəm'],
  },
  {
    question: 'Səni ən çox nə yorur?',
    answers: ['Hər gün eyni marşrut', 'Nəticəsiz iclaslar', 'Yeni heç nə öyrənməmək', 'Hamının susması', 'Yolda itən vaxt'],
  },
  {
    question: 'Bir il sonra özünü harada görürsən?',
    answers: ['Pasportumda yeni möhürlərlə', 'Qurduğumuz bir yerin açılışında', 'Yeni sahəmdə', 'Səhnədə danışanda', 'Öz işimi bütün dünyaya göstərəndə'],
  },
];
