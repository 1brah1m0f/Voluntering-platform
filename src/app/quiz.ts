import { QUIZ_TITLE, QUIZ_TYPES, type QuizType } from '../content/quiz.ts';
import type { Opportunity } from './types';

export const QUIZ_COPY = {
  az: { title: QUIZ_TITLE, invite: '5 sual, 1 dəqiqə. Nəticəni story-də paylaş.' },
  en: { title: 'Which kind of volunteer are you?', invite: '5 questions, 1 minute, in Azerbaijani. Share the result in a story.' },
};

/** The type chosen most often; of equal ones, the first chosen. */
export function volunteerType(answers: number[]): QuizType {
  const counts = new Map<number, number>();
  for (const a of answers) counts.set(a, (counts.get(a) ?? 0) + 1);
  let best = answers[0];
  for (const [a, n] of counts) if (n > counts.get(best)!) best = a;
  return QUIZ_TYPES[best];
}

/** Open openings like this type, the closest first. `open` is by deadline. */
export function openingsFor(type: QuizType, open: Opportunity[]): Opportunity[] {
  const score = (o: Opportunity) =>
    (type.kinds.includes(o.kind) || (type.id === 'digital' && o.is_online) ? 4 : 0) + o.interests.filter((i) => type.topics.includes(i)).length + (o.costs === 'full' ? 1 : 0);
  return open.filter((o) => score(o) > 1).sort((a, b) => score(b) - score(a));
}

const KEY = 'openly_volunteer_type';
export function quizDone(): QuizType | undefined {
  try {
    const id = localStorage.getItem(KEY);
    return QUIZ_TYPES.find((t) => t.id === id);
  } catch {
    return undefined;
  }
}
export function rememberType(id: string) {
  try {
    localStorage.setItem(KEY, id);
  } catch {
    /* Private mode: the invitation just stays. */
  }
}
