import { useMemo, useState } from 'react';
import { ArrowLeft, Compass, Hammer, Laptop, Megaphone, NotebookPen, Share, type LucideIcon } from 'lucide-react';
import { QUIZ_QUESTIONS, QUIZ_TITLE, type QuizType } from '../../content/quiz';
import { useAuth } from '../AuthContext';
import { backend } from '../backend';
import { useData } from '../DataContext';
import { OpportunityRow, RowList } from '../OpportunityRow';
import { Heading } from '../panels';
import { openingsFor, quizDone, rememberType, volunteerType } from '../quiz';
import { StoryDialog } from '../story/StoryDialog';
import { useAppText } from '../text';
import { SaveButton } from '../ui';
import { daysUntil } from '../util';

const LOOK: Record<QuizType['id'], { color: string; Icon: LucideIcon }> = {
  explorer: { color: '#b84600', Icon: Compass },
  maker: { color: '#00702d', Icon: Hammer },
  learner: { color: '#0059bd', Icon: NotebookPen },
  leader: { color: '#6a39c0', Icon: Megaphone },
  digital: { color: '#086f8e', Icon: Laptop },
};

/** /test: "Sən hansı könüllüsən?" Five questions, a type, openings like it, and a picture to share. In Azerbaijani only. */
export default function QuizPage() {
  const [answers, setAnswers] = useState<number[]>([]);
  const [kept, setKept] = useState(quizDone);
  const done = answers.length === QUIZ_QUESTIONS.length;
  const type = done ? volunteerType(answers) : kept;
  const n = answers.length;

  if (type) {
    return (
      <Result
        type={type}
        onAgain={() => {
          setKept(undefined);
          setAnswers([]);
          window.scrollTo(0, 0);
        }}
      />
    );
  }

  const answer = (i: number) => {
    const next = [...answers, i];
    if (next.length === QUIZ_QUESTIONS.length) rememberType(volunteerType(next).id);
    setAnswers(next);
    window.scrollTo(0, 0);
  };
  const q = QUIZ_QUESTIONS[n];
  // The types stand in another order in each question.
  const order = [0, 1, 2, 3, 4].map((i) => (i * 2 + n * 3 + 1) % 5);
  return (
    <div lang="az" className="mx-auto max-w-xl">
      <h1 className={n ? 'text-base font-semibold text-slate-600!' : 'page-title'}>{QUIZ_TITLE}</h1>
      <div role="img" aria-label={`${QUIZ_QUESTIONS.length} sualdan ${n + 1}-ci`} className="mt-4 flex gap-1.5">
        {QUIZ_QUESTIONS.map((x, i) => (
          <span key={x.question} className={`h-1.5 flex-1 rounded-full transition-colors duration-300 ${i <= n ? 'bg-brand-600' : 'bg-slate-200'}`} />
        ))}
      </div>
      <div key={n} className="mt-7 animate-[rise_0.25s_var(--ease-openly)]">
        <h2 className="text-xl font-bold leading-snug sm:text-2xl">{q.question}</h2>
        <ul className="mt-4 space-y-3">
          {order.map((i) => (
            <li key={i}>
              <button type="button" onClick={() => answer(i)} className="card min-h-14 w-full px-5 py-3.5 text-left font-medium text-ink transition duration-150 ease-openly hover:shadow-lift active:scale-[0.99]">
                {q.answers[i]}
              </button>
            </li>
          ))}
        </ul>
        {n > 0 && (
          <button type="button" onClick={() => setAnswers(answers.slice(0, -1))} className="mt-4 inline-flex min-h-11 items-center gap-1.5 font-semibold text-brand-700 hover:underline">
            <ArrowLeft className="h-4 w-4" aria-hidden="true" />
            Əvvəlki sual
          </button>
        )}
      </div>
    </div>
  );
}

function Result({ type, onAgain }: { type: QuizType; onAgain: () => void }) {
  const { tx } = useAppText();
  const { opportunities } = useData();
  const { profile, setProfile } = useAuth();
  const [story, setStory] = useState(false);
  const [added, setAdded] = useState(false);
  const { color, Icon } = LOOK[type.id];
  const fits = useMemo(
    () => openingsFor(type, (opportunities ?? []).filter((o) => o.published && daysUntil(o.deadline) >= 0).sort((a, b) => a.deadline.localeCompare(b.deadline))),
    [type, opportunities],
  );
  const place = fits.find((o) => !o.is_online && o.country)?.country ?? '';
  const missing = profile ? type.topics.filter((x) => !profile.interests.includes(x)) : [];
  const add = async () => {
    try {
      setProfile(await backend.updateProfile({ interests: [...profile!.interests, ...missing] }));
      setAdded(true);
    } catch (err) {
      console.error('[quiz] interests failed', err);
      alert(tx.saveError);
    }
  };
  return (
    <div lang="az" className="mx-auto max-w-xl">
      <section aria-label={QUIZ_TITLE} className="rounded-2xl p-6 text-[#fff] sm:p-8" style={{ backgroundColor: color }}>
        <Icon className="h-11 w-11" aria-hidden="true" />
        <p className="mt-5 font-semibold">Sən</p>
        <h1 className="text-[2.5rem] font-bold leading-tight tracking-[-0.02em] text-[#fff]">{type.name}</h1>
        <p className="mt-1 text-lg font-medium">{type.line}</p>
      </section>
      <p className="mt-5 text-lg leading-relaxed text-ink">{type.text}</p>
      <div className="mt-5 grid gap-2.5 sm:grid-cols-2">
        <button type="button" onClick={() => setStory(true)} className="btn-primary min-h-12">
          <Share className="h-5 w-5" aria-hidden="true" />
          Story-də paylaş
        </button>
        <button type="button" onClick={onAgain} className="btn-secondary min-h-12">
          Yenidən keç
        </button>
      </div>
      {added && (
        <p role="status" className="mt-5 text-emerald-700">
          Maraqların yeniləndi
        </p>
      )}
      {missing.length > 0 && (
        <div className="mt-5 rounded-2xl bg-brand-50 p-4 text-ink">
          <p>Bu tipin mövzularını maraqlarına əlavə etsən, yeni fürsətlər buna görə seçiləcək.</p>
          <button type="button" onClick={add} className="mt-1 min-h-10 font-semibold text-brand-700 hover:underline">
            Maraqlarıma əlavə et
          </button>
        </div>
      )}
      {fits.length > 0 && (
        <div className="mt-8">
          <Heading title={fits.length === 1 ? 'Sənə uyğun fürsət' : 'Sənə uyğun fürsətlər'} to="/app" link="Hamısı" />
          <RowList>
            {fits.slice(0, 3).map((o) => (
              <OpportunityRow key={o.id} o={o} action={<SaveButton id={o.id} plain />} />
            ))}
          </RowList>
        </div>
      )}
      {story && (
        <StoryDialog
          onClose={() => setStory(false)}
          stories={[{ id: 'quiz', name: QUIZ_TITLE, lead: 'Mən hansı könüllüyəm?', headline: type.name, text: type.line, facts: [...(place ? [`Mənim yerim: ${place}`] : []), 'Bəs sən? Testi keç.'], country: place, link: `${window.location.origin}/test` }]}
        />
      )}
    </div>
  );
}
