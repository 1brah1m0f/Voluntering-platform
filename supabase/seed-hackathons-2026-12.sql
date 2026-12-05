-- Open online/hybrid hackathons that accept participants from Azerbaijan
-- (checked 5 December 2026 on each event's official Devpost page and rules:
-- "All countries/territories, excluding standard exceptions"; Azerbaijan is
-- not among the exceptions).
-- Run in Supabase: SQL Editor → New query → paste → Run.
-- Safe to re-run: rows whose url already exists are skipped.
-- The table requires deadline <= start_date. Where registration stays open
-- during the event, deadline is set to the start date (the earlier, safe
-- date) and the real submission deadline is written in the description.

insert into public.hackathons
  (title, organizer, format, location, deadline, start_date, end_date,
   team_min, team_max, prize, technologies, themes, level, eligibility,
   description, url, published)
select v.title, v.organizer, v.format, v.location, v.deadline::date, v.start_date::date, v.end_date::date,
       v.team_min, v.team_max, v.prize, v.technologies, v.themes, v.level, v.eligibility,
       v.description, v.url, true
from (values
  (
    'Cosmo Hacks 2026', 'Cosmo Hacks', 'online', '',
    '2026-12-19', '2026-12-19', '2027-01-18', 1, 4,
    '$700 nağd + sponsor bonusları', array[]::text[], array['Education', 'Community'], 'beginner',
    '13 yaşdan yuxarı orta məktəb və universitet tələbələri. Bütün ölkələr (Devpost standart istisnaları xaric). Komandadakı hər kəs eyni bölmədə olmalıdır.',
    'Tələbə və icma həyatını yaxşılaşdıran layihələr üçün aylıq pulsuz onlayn hakaton. Fərdi və ya 4 nəfərə qədər komanda ilə iştirak etmək olar. Seminarlar və mentorlar var, yeni başlayanlar üçün uyğundur. Layihələr 18 yanvar 2027, 16:00 CST-yə qədər təqdim edilir.',
    'https://cosmohacks.devpost.com/'
  ),
  (
    'HackOut! 2027: Technology for Good', 'BranchOut! Veritas Education Leaders', 'online', '',
    '2026-12-31', '2027-01-01', '2027-01-31', 2, 4,
    '$3,000 nağd', array['AI', 'Quantum'], array['Finance', 'Biomedical', 'Sustainability', 'Lifestyle', 'Quantum'], 'beginner',
    '13–18 yaş, 9–12-ci sinif şagirdləri. Bütün ölkələr (Devpost standart istisnaları xaric). Yalnız 2–4 nəfərlik komandalar; fərdi iştirak qəbul edilmir.',
    'Real problemi həll edən tətbiq, sayt və ya proqram üçün bir aylıq pulsuz onlayn hakaton. Qeydiyyat 1 yanvar 2027-də (EST) bağlanır. Yalnız yanvar ayında yaradılmış layihələr qəbul olunur. Komandası olmayanlar qeydiyyat formasında komanda tapılmasını istəyə bilər.',
    'https://hackout-branchout.devpost.com/'
  ),
  (
    'AI for Human Impact: A Global BASIS Hackathon', 'NNEA / BASIS tələbə komandası', 'online', '',
    '2027-01-16', '2027-02-06', '2027-02-12', 2, 4,
    '$10,200 nağd', array['AI', 'Machine Learning'], array['Health', 'Education', 'Accessibility', 'Sustainability'], 'beginner',
    '9–12-ci sinif şagirdləri, istənilən məktəbdən və ölkədən. Rəsmi məktəb e-poçtu tələb olunur. 18 yaşdan kiçiklər üçün valideyn icazəsi lazımdır. Yalnız 2–4 nəfərlik komandalar.',
    'Real insanların ehtiyaclarına cavab verən süni intellekt alətləri qurmaq üçün bir həftəlik onlayn hakaton. Hər layihədə problemi yaşayan ən azı bir real insan iştirak etməlidir. Qeydiyyat 16 yanvar 2027-də bağlanır, layihələr 12 fevral 2027-yə qədər təqdim edilir.',
    'https://basisglobalhackathon.devpost.com/'
  ),
  (
    'DeveloperWeek 2027 Hackathon', 'DevNetwork', 'hybrid', 'Santa Clara Convention Center, ABŞ + onlayn',
    '2027-01-25', '2027-01-25', '2027-02-11', 1, 5,
    '$11,000 nağd', array['AI', 'IoT', 'Enterprise'], array['Machine Learning/AI', 'Enterprise', 'IoT'], 'all',
    'Yaşadığı ölkədə yetkinlik yaşına çatmış şəxslər. Bütün ölkələr (Devpost standart istisnaları xaric). Onlayn iştirak mümkündür.',
    'Sponsor çağırışlarına əsaslanan hakaton: onlayn mərhələ 25 yanvar–11 fevral 2027, əyani mərhələ və mükafatlandırma 9–11 fevral 2027-də Santa Clarada. Komandalar 1–5 nəfərdir və Devpost-da formalaşır. Devpost-da əvvəlcədən qeydiyyat tələb olunur.',
    'https://developerweek-2027-hackathon.devpost.com/'
  )
) as v(title, organizer, format, location, deadline, start_date, end_date, team_min, team_max,
       prize, technologies, themes, level, eligibility, description, url)
where not exists (select 1 from public.hackathons h where h.url = v.url);
