-- Open opportunities for participants from Azerbaijan, taken from the
-- SALTO-Youth European Training Calendar (checked 5 December 2026).
-- Each listing names Azerbaijan, or "Partner Countries Neighbouring the EU"
-- (which includes Azerbaijan), among the participating countries.
-- Run in Supabase: SQL Editor → New query → paste → Run.
-- Safe to re-run: rows whose url already exists are skipped.
-- created_at is set one day back so free users see them right away.

insert into public.opportunities
  (title, program, organizer, kind, country, city, is_online, interests,
   deadline, start_date, end_date, costs, url, description, published, created_at)
select v.title, v.program, '', v.kind, v.country, v.city, v.is_online, v.interests,
       v.deadline::date, v.start_date::date, v.end_date::date, v.costs, v.url, v.description, true,
       now() - interval '1 day'
from (values
  (
    'Small steps, big impact: Developing KA153 projects',
    'Erasmus+', 'training', 'Xorvatiya', 'Zaqreb', false, array['education'],
    '2026-12-10', '2027-01-18', '2027-01-21', 'partial',
    'https://www.salto-youth.net/tools/european-training-calendar/training/small-steps-big-impact-developing-ka153-projects.15598/',
    'Erasmus+ KA153 (gənclər işçilərinin mobilliyi) layihələri hazırlamağı öyrədən təlim kursu. Yaşayış və yemək qarşılanır; iştirak haqqı və yol xərci Milli Agentlikdən asılıdır. Gənclər işçiləri və gənc liderlər üçündür.'
  ),
  (
    'Pedagogy of the Pitch: Football as a tool',
    'Erasmus+', 'training', 'Belçika', 'Antverpen', false, array['sports', 'inclusion'],
    '2026-12-11', '2027-04-11', '2027-04-15', 'full',
    'https://www.salto-youth.net/tools/european-training-calendar/training/pedagogy-of-the-pitch-football-as-a-tool.15479/',
    'Futboldan həssas gənclərlə işdə və icma quruculuğunda alət kimi istifadəni öyrədən təlim. İştirak, yaşayış və yemək pulsuzdur; yol xərci proqramdan sonra məsafəyə görə geri ödənilir.'
  ),
  (
    'Traditional Games for Inclusion: From Local Heritage to Global Cooperation',
    'Erasmus+', 'online', '', '', true, array['sports', 'inclusion', 'culture_arts'],
    '2026-12-13', '2026-12-16', '2026-12-16', 'full',
    'https://www.salto-youth.net/tools/european-training-calendar/training/traditional-games-for-inclusion-from-local-heritage-to-global-cooperation.15591/',
    'Ənənəvi oyunların inklüziya və qeyri-formal təhsildə istifadəsinə dair 1 saatlıq pulsuz onlayn görüş və tərəfdaş axtarışı (Zoom).'
  ),
  (
    'Money Matters: Take Control of Your Financial Future',
    'Erasmus+', 'online', '', '', true, array['entrepreneurship', 'education'],
    '2026-12-13', '2026-12-14', '2026-12-14', 'full',
    'https://www.salto-youth.net/tools/european-training-calendar/training/financial-education-money-matters-take-control-of-your-financial-future.15551/',
    'Gənclər və gənc idmançılar üçün maliyyə savadlılığı üzrə 60 dəqiqəlik interaktiv pulsuz onlayn vebinar.'
  ),
  (
    'Unwrap Your Year: A Little Gift of Reflection to Yourself',
    'SALTO-Youth', 'online', '', '', true, array['health'],
    '2026-12-13', '2026-12-19', '2026-12-19', 'full',
    'https://www.salto-youth.net/tools/european-training-calendar/training/unwrap-your-year-a-little-gift-of-reflection-to-yourself.15590/',
    '2026-cı ili yaradıcı fəaliyyətlərlə dəyərləndirmək üçün interaktiv onlayn seminar. İştirak pulsuzdur.'
  ),
  (
    'Egal''Asso: Gender Equality in Associations',
    'Erasmus+', 'online', '', '', true, array['human_rights', 'inclusion'],
    '2026-12-13', '2026-12-15', '2026-12-15', 'full',
    'https://www.salto-youth.net/tools/european-training-calendar/training/egal-asso-gender-equality-in-associations.15607/',
    'Kiçik təşkilatlarda gender bərabərliyi mövzusunda onlayn seminar: ilhamverici portretlər, escape oyunları və təcrübələr. İştirak pulsuzdur.'
  ),
  (
    'EU Youth Dialogue online Capacity Building',
    'Erasmus+', 'online', '', '', true, array['education'],
    '2026-12-19', '2026-12-20', '2027-01-31', 'full',
    'https://www.salto-youth.net/tools/european-training-calendar/training/eu-youth-dialogue-online-capacity-building.15605/',
    'Gənclərin icmada iştirakını və Aİ Gənclər Dialoqunu izah edən pulsuz onlayn kurs. Gənclər, gənclər işçiləri və müəllimlər üçündür.'
  ),
  (
    'Europe Talks Solidarity: Solidarity in Education, Training, Youth, Volunteering and Sport',
    'Erasmus+', 'seminar', 'Avstriya', 'Vyana', false, array['education', 'inclusion'],
    '2026-12-20', '2027-03-16', '2027-03-19', 'partial',
    'https://www.salto-youth.net/tools/european-training-calendar/training/europe-talks-solidarity-exploring-the-role-of-solidarity-in-education-training-youth-volunteering-and-sport.15564/',
    'Təhsil, gənclik, könüllülük və idmanda həmrəylik dəyərinə həsr olunmuş beynəlxalq konfrans. Yaşayış və yemək qarşılanır; iştirak haqqı və yol xərci Milli Agentlikdən asılıdır.'
  ),
  (
    'Systemic Education: Intuition in Youth Work',
    'SALTO-Youth', 'online', '', '', true, array['education'],
    '2026-12-31', '2027-01-21', '2027-01-21', 'full',
    'https://www.salto-youth.net/tools/european-training-calendar/training/systemic-education-intuition-in-youth-work-with-martijn-meima.15571/',
    'Qrup dinamikasını anlamaq üçün sistemli alətlər və intuisiya mövzusunda 2 saatlıq pulsuz onlayn vebinar. Youthpass sertifikatı verilir.'
  ),
  (
    'Generations Together - Training Course on Strengthening Solidarity Through Youth Work',
    'Erasmus+', 'training', 'Azərbaycan', '', false, array['inclusion', 'education'],
    '2026-12-31', '2027-05-10', '2027-05-15', 'partial',
    'https://www.salto-youth.net/tools/european-training-calendar/training/generations-together-training-course-on-strengthening-solidarity-through-youth-work.15550/',
    'Nəsillərarası həmrəyliyi gənclər işinə tətbiq etməyi öyrədən 4 günlük təlim, Azərbaycanda keçiriləcək. Yaşayış və yemək qarşılanır, yol xərci göndərən Milli Agentlik/SALTO tərəfindən ödənilir; iştirak haqqı ölkəyə görə dəyişir.'
  ),
  (
    'From Lived Experience to Opportunity, Knowledge and Action: European Dialogue Forum 2027',
    'SALTO-Youth', 'seminar', 'Polşa', 'Varşava', false, array['human_rights', 'inclusion'],
    '2027-03-09', '2027-06-24', '2027-06-25', 'none',
    'https://www.salto-youth.net/tools/european-training-calendar/training/from-lived-experience-to-opportunity-knowledge-and-action-european-dialogue-capacity-building-forum-2027.15346/',
    'Gənc qaçqın, miqrant və vətəndaşlığı olmayan dəyişiklik yaradanları, gənclər işçilərini və tədqiqatçıları bir araya gətirən forum. Yaşayış təmin edilmir; iştirak haqqı pilləli ola bilər.'
  ),
  (
    'Youth Digital Leaders: Empowering Youth Workers for a Safer Digital World',
    'SALTO-Youth', 'training', 'İtaliya', 'Roma', false, array['digital', 'education'],
    '2027-05-07', '2027-06-21', '2027-06-24', 'none',
    'https://www.salto-youth.net/tools/european-training-calendar/training/youth-digital-leaders-empowering-youth-workers-for-a-safer-digital-world.15595/',
    'Rəqəmsal savadlılıq və onlayn təhlükəsizlik üzrə 4 günlük təlim kursu. İştirak haqqı 320 avrodur; yaşayış, yemək və yol xərcləri qarşılanmır.'
  ),
  (
    'Soulo - Moving Through Culture (Study Visit)',
    'SALTO-Youth', 'training', 'Misir', 'Qahirə', false, array['culture_arts', 'inclusion'],
    '2026-12-18', '2027-02-01', '2027-02-07', 'none',
    'https://www.salto-youth.net/tools/european-training-calendar/training/soulo-moving-through-culture.15489/',
    'Rəqs, musiqi və mədəni irsdən mədəniyyətlərarası dialoq və inklüziya aləti kimi istifadəni öyrədən tədris səfəri (10 nəfər). Şərq Tərəfdaşlığı ölkələrinə açıqdır. İştirak haqqı 150 avrodur (6 gecə yaşayış və yemək daxil); yol xərcini iştirakçı özü ödəyir.'
  ),
  (
    'EaP Civil Society Fellowship 2027',
    'Eastern Partnership', 'other', '', '', true, array['human_rights', 'digital', 'entrepreneurship'],
    '2026-12-11', null, null, 'unknown',
    'https://euneighbourseast.eu/opportunities/civil-society-fellowship-programme-opens-applications-for-2027/',
    'Şərq Tərəfdaşlığı ölkələrindən (Azərbaycan daxil) 18 yaşdan yuxarı vətəndaş fəallar üçün təqaüd proqramı: orta hesabla 5000 avro maliyyə dəstəyi, mentorluq və beynəlxalq tədbirlər. İki istiqamət var: icma fəallığı və vətəndaş texnologiyaları (civic tech). Konsept qeydi 11 dekabr 2026-ya qədər, seçilənlər tam müraciəti 2 fevral 2027-yə qədər təqdim edir.'
  )
) as v(title, program, kind, country, city, is_online, interests, deadline, start_date, end_date, costs, url, description)
where not exists (select 1 from public.opportunities o where o.url = v.url);
