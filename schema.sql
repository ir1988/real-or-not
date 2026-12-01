-- =========================================================
--  "אמיתי או מומצא?" – סכמת מסד נתונים ל־Supabase
--  להריץ פעם אחת ב־Supabase: SQL Editor → New query → Run
--  אחרי זה להריץ את seed.sql כדי למלא את טבלת החיות.
-- =========================================================

-- 1) החיות שמופיעות בחפיסה
create table if not exists animals (
  id         smallint generated always as identity primary key,
  name_he    text    not null,
  name_sci   text,
  claim      text    not null,          -- המשפט שמופיע על הכרטיס
  is_real    boolean not null,          -- התשובה הנכונה
  wiki_title text,                      -- לשליפת תמונה מוויקיפדיה, כשאין קובץ תמונה
  image      text,                      -- נתיב לקובץ תמונה באתר, למשל images/glass-parrot.jpg
  details    jsonb,                     -- שקופיות המידע הפנימיות: [{title, text}]
  active     boolean not null default true
);

-- 2) המשתתפים (בלי שם, בלי מייל – אנונימי)
create table if not exists participants (
  id             uuid primary key,      -- נוצר בדפדפן
  created_at     timestamptz not null default now(),
  gender         text check (gender in ('female','male','other','na')),
  birth_year     smallint check (birth_year between 1920 and 2020),
  biology_level  text check (biology_level in ('none','school_basic','school_major','ba','grad','pro')),
  field          text check (field in ('life_sci','exact_sci','engineering','art_design','humanities','social_sci','other')),
  nature_media   text check (nature_media in ('never','rarely','monthly','weekly')),
  self_knowledge smallint check (self_knowledge between 1 and 5),
  consent        boolean not null check (consent),
  -- מידע טכני שנאסף אוטומטית
  device         text,                  -- 'touch' / 'mouse'
  screen_w       smallint,
  screen_h       smallint,
  lang           text,
  tz             text,
  user_agent     text
);

-- 3) כרטיס אחד: תשובה ראשונה, קריאת ההסבר, תשובה סופית
create table if not exists swipes (
  id             uuid primary key,      -- נוצר בדפדפן, כדי לקשר אליו את detail_views
  participant_id uuid not null references participants(id) on delete cascade,
  animal_id      smallint not null references animals(id),
  position       smallint not null,     -- מקום הכרטיס בחפיסה (0, 1, 2...)
  first_answer   boolean not null,      -- התשובה הראשונה (true = אמיתית)
  final_answer   boolean not null,      -- התשובה אחרי קריאת ההסבר
  method         text check (method in ('drag','button','key')),  -- איך ענה בפעם הראשונה
  -- התנהגות סמויה:
  response_ms    integer,               -- מהופעת הכרטיס עד התשובה הראשונה
  first_move_ms  integer,               -- מהופעת הכרטיס עד המגע או התנועה הראשונה
  drag_changes   smallint,              -- כמה פעמים שינה כיוון גרירה (היסוס)
  max_drag_px    smallint,              -- המרחק המקסימלי שגרר
  explain_ms     integer,               -- כמה זמן עבר מהצגת ההסבר עד התשובה הסופית
  slides_total   smallint,              -- כמה שקופיות היו בהסבר
  read_all       boolean,               -- האם הגיע עד השקופית האחרונה
  feedback_ms    integer,               -- כמה זמן נשאר במסך התשובה הנכונה
  created_at     timestamptz not null default now(),
  unique (participant_id, animal_id)
);

-- 4) ההחלקה הפנימית בהסבר: כל ביקור בשקופית
create table if not exists detail_views (
  id          uuid primary key default gen_random_uuid(),
  swipe_id    uuid not null references swipes(id) on delete cascade,
  slide_index smallint not null,        -- 0 = איפה חי, 1 = עוד משהו מעניין
  visit_no    smallint not null,        -- כניסה ראשונה/שנייה לאותה שקופית
  dwell_ms    integer not null,         -- כמה זמן נשאר בשקופית
  arrived_by  text check (arrived_by in ('open','swipe','button','key','dot')),
  created_at  timestamptz not null default now()
);

create index if not exists swipes_participant_idx on swipes(participant_id);
create index if not exists detail_views_swipe_idx on detail_views(swipe_id);

-- =========================================================
--  אבטחה (Row Level Security)
--  הדפדפן משתמש במפתח הציבורי (anon). מותר לו:
--    לקרוא את החיות, ולהוסיף שורות. אסור לו לקרוא נתוני משתתפים.
--  את התוצאות קוראים רק מתוך לוח הבקרה של Supabase.
-- =========================================================
alter table animals      enable row level security;
alter table participants enable row level security;
alter table swipes       enable row level security;
alter table detail_views enable row level security;

drop policy if exists "read active animals" on animals;
create policy "read active animals" on animals
  for select to anon using (active);

drop policy if exists "insert participant" on participants;
create policy "insert participant" on participants
  for insert to anon with check (true);

drop policy if exists "insert swipe" on swipes;
create policy "insert swipe" on swipes
  for insert to anon with check (true);

drop policy if exists "insert detail view" on detail_views;
create policy "insert detail view" on detail_views
  for insert to anon with check (true);

grant select on animals to anon;
grant insert on participants, swipes, detail_views to anon;

-- =========================================================
--  תצוגה מוכנה לניתוח: שורה לכל החלקה, עם פרטי המשתתף
--  (security_invoker = רק מי שמורשה לקרוא את הטבלאות רואה אותה)
-- =========================================================
create or replace view results with (security_invoker = true) as
select
  s.participant_id, p.gender,
  extract(year from p.created_at)::int - p.birth_year as age,
  p.biology_level, p.field, p.nature_media, p.self_knowledge, p.device,
  s.position, a.name_he, a.is_real,
  s.first_answer, s.final_answer,
  (s.first_answer = a.is_real) as first_correct,
  (s.final_answer = a.is_real) as final_correct,
  (s.first_answer <> s.final_answer) as changed,
  s.method, s.response_ms, s.first_move_ms, s.drag_changes, s.max_drag_px,
  s.explain_ms, s.read_all, s.feedback_ms,
  coalesce(d.slides_seen, 0) as slides_seen,
  coalesce(d.detail_ms, 0)   as detail_ms,
  s.created_at
from swipes s
join participants p on p.id = s.participant_id
join animals a      on a.id = s.animal_id
left join (
  select swipe_id, count(distinct slide_index) as slides_seen, sum(dwell_ms) as detail_ms
  from detail_views group by swipe_id
) d on d.swipe_id = s.id;

revoke all on results from anon, authenticated;
