# אמיתית או מומצאת? – משחק החלקה על בעלי חיים

אפליקציית ווב בסגנון טינדר. בכל כרטיס יש תמונה ותיאור של בעל חיים מוזר, וכל כרטיס עובר ארבעה שלבים:

1. **תשובה ראשונה:** מחליקים ימינה אם החיה **אמיתית** ושמאלה אם היא **מומצאת**.
2. **הסבר:** שתי שקופיות מידע שמחליקים ביניהן. בחיה אמיתית המידע אמיתי. בחיה מומצאת גם ההסבר מומצא, באותו סגנון.
3. **תשובה סופית:** נשארים עם התשובה הראשונה או משנים אותה.
4. **התשובה הנכונה.**

כך אפשר למדוד גם כמה ההסבר משכנע, וגם אם קוראים אותו עד הסוף.
כל התשובות ונתוני ההתנהגות נשמרים ב־Supabase, והאתר מתארח ב־Vercel.

## הקבצים

| קובץ | מה יש בו |
|---|---|
| `index.html` | כל האפליקציה בקובץ אחד: HTML, עיצוב וקוד |
| `schema.sql` | הטבלאות, הרשאות האבטחה ותצוגת `results` לניתוח |
| `seed.sql` | 22 החיות שבחפיסה: 14 אמיתיות ו־8 מומצאות |
| `images/` | התמונות של החיות המומצאות ושל שני החתולים. לשאר החיות האמיתיות האפליקציה מביאה צילום מוויקיפדיה |
| `animals.json` | המקור של רשימת החיות. עורכים כאן, ואז מריצים את `build.py` |
| `build.py` | מייצר את `seed.sql` מחדש ומעדכן את רשימת ההדגמה בתוך `index.html` |

בלי פרטי Supabase האפליקציה עובדת **במצב הדגמה**: הנתונים לא נשמרים, ובסוף המשחק מוצג כל מה שהיה נשמר.

## שלב 1: Supabase

1. פותחים פרויקט חדש ב־[supabase.com](https://supabase.com).
2. נכנסים ל־**SQL Editor**, מדביקים את כל התוכן של `schema.sql` ולוחצים **Run**.
3. עושים אותו דבר עם `seed.sql`.
4. נכנסים ל־**Project Settings ← API Keys** ומעתיקים שני דברים: את **Project URL** ואת ה־**Publishable key** (בפרויקטים ישנים: `anon public`).
5. מדביקים אותם בראש הסקריפט ב־`index.html`:
   ```js
   const SUPABASE_URL = 'https://xxxx.supabase.co';
   const SUPABASE_KEY = 'sb_publishable_...';
   ```
   זה מפתח ציבורי, ומותר שיופיע בקוד. ההגנה על הנתונים מגיעה מהרשאות RLS: הדפדפן יכול רק לקרוא את החיות ולהוסיף שורות, ואינו יכול לקרוא נתוני משתתפים.

## שלב 2: Vercel

**דרך GitHub:** מעלים את התיקייה ל־repository. אחר כך ב־[vercel.com](https://vercel.com) לוחצים **Add New ← Project ← Import**, בוחרים **Framework: Other**, משאירים את Build Command ריק ולוחצים **Deploy**.

**דרך שורת הפקודה:** מריצים `npx vercel` מתוך התיקייה.

אין שלב בנייה. זה אתר סטטי.

## מה נשמר

**participants**: משתתף אחד בכל שורה, בלי שם. נשמרים מגדר, שנת לידה, רמת לימודי ביולוגיה, תחום לימודים, תדירות צפייה בתוכן טבע ובקיאות לפי דיווח עצמי (1–5). נשמרים גם נתונים טכניים: סוג מכשיר (מגע או עכבר), גודל מסך, שפה ואזור זמן.

**swipes**: שורה אחת לכל כרטיס.
- `first_answer`: התשובה הראשונה.
- `final_answer`: התשובה אחרי ההסבר.
- `position`: מקום הכרטיס בחפיסה. הסדר אקראי לכל משתתף.
- `method`: איך ענה בפעם הראשונה – גרירה (drag), כפתור (button) או מקלדת (key).
- `response_ms`: הזמן מהופעת הכרטיס ועד התשובה הראשונה.
- `first_move_ms`: הזמן עד המגע הראשון.
- `drag_changes`: כמה פעמים שינה כיוון בזמן הגרירה, מדד להיסוס.
- `max_drag_px`: המרחק המקסימלי שגרר.
- `explain_ms`: כמה זמן עבר מהצגת ההסבר ועד התשובה הסופית.
- `read_all`: האם הגיע עד השקופית האחרונה של ההסבר.
- `feedback_ms`: כמה זמן נשאר במסך התשובה הנכונה.

**detail_views**: ההחלקה הפנימית בהסבר. כל שורה היא ביקור בשקופית, ונשמרים בה:
- `dwell_ms`: כמה זמן נשאר בשקופית.
- `visit_no`: מספר הביקור בשקופית (ראשון, שני...).
- `arrived_by`: איך הגיע אליה – פתיחה, החלקה, נקודות או מקלדת.

בתצוגה `results` יש עמודות מוכנות: `first_correct`, `final_correct` ו־`changed` (האם שינה את התשובה).

## קריאת התוצאות

ב־**SQL Editor**:

```sql
-- כל הנתונים בטבלה אחת (אפשר לייצא ל־CSV)
select * from results order by created_at;

-- אחוז תשובות נכונות לפי רמת לימודי ביולוגיה
select biology_level, count(distinct participant_id) as people,
       round(avg(final_correct::int) * 100) as pct_correct,
       round(avg(response_ms)) as avg_ms
from results group by biology_level order by pct_correct desc;

-- אילו חיות הכי מבלבלות
select name_he, is_real, round(avg(final_correct::int) * 100) as pct_correct, round(avg(response_ms)) as avg_ms
from results group by name_he, is_real order by pct_correct;

-- כמה ההסבר משכנע: שינויי תשובה לפי סוג החיה
select is_real,
       round(avg(changed::int) * 100) as pct_changed,
       round(avg((changed and final_correct)::int) * 100) as pct_changed_to_right,
       round(avg((changed and not final_correct)::int) * 100) as pct_changed_to_wrong,
       round(avg(read_all::int) * 100) as pct_read_all
from results group by is_real;

-- האם מי שקרא את כל ההסבר משנה דעה יותר?
select read_all, round(avg(changed::int) * 100) as pct_changed, round(avg(explain_ms)) as avg_explain_ms
from results group by read_all;
```

## שינוי החפיסה

אפשר לערוך את החיות ישירות ב־**Table Editor ← animals**. כדי להוציא כרטיס מהמשחק, מסמנים בו `active = false`.
אפשר גם לערוך את `animals.json`, להריץ `python3 build.py` ולהריץ מחדש את `seed.sql`.

## הערות

- **החיות המומצאות הומצאו בשביל המשחק.** לפני שמשתמשים במשחק, כדאי לוודא שאף אחת מהן לא דומה במקרה לחיה אמיתית.
- **אפשר לרמות.** תלמיד שיפתח את כלי המפתחים בדפדפן יוכל לראות את התשובות (`is_real`). לצורך הדגמה זה סביר.
- **התמונות של החיות האמיתיות** נשלפות בזמן אמת מוויקיפדיה, לפי `wiki_title`. לחתולים יש קבצי תמונה בתיקייה `images`.
- **ההסברים של החיות המומצאות** נכתבו בשביל המשחק. אפשר לשנות אותם ב־`animals.json` או ישירות ב־Supabase, בעמודה `details`.
- **החלקה לא נשמרת אם עוזבים באמצע.** החלקה נשמרת כשעוברים לכרטיס הבא. מי שסוגר את הדף כשמסך התשובה פתוח, ההחלקה האחרונה שלו לא תישמר.
