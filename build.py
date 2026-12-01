"""Builds seed.sql and embeds the demo deck in index.html, both from animals.json.
Run after editing animals.json:  python3 build.py
"""
import json, re, pathlib

root = pathlib.Path(__file__).parent
animals = json.loads((root / "animals.json").read_text(encoding="utf-8"))

def q(v):
    if v is None:
        return "null"
    if isinstance(v, bool):
        return "true" if v else "false"
    return "'" + str(v).replace("'", "''") + "'"

rows = []
for a in animals:
    details = q(json.dumps(a["details"], ensure_ascii=False)) + "::jsonb" if a.get("details") else "null"
    rows.append(f"  ({q(a['name_he'])}, {q(a.get('name_sci'))}, {q(a['claim'])}, {q(a['is_real'])}, {q(a.get('wiki_title'))}, {q(a.get('image'))}, {details})")

seed = ("-- נתוני התחלה: החיות בחפיסה. נוצר אוטומטית מ־animals.json\n"
        "-- להריץ ב־SQL Editor אחרי schema.sql\n"
        "insert into animals (name_he, name_sci, claim, is_real, wiki_title, image, details) values\n"
        + ",\n".join(rows) + ";\n")
(root / "seed.sql").write_text(seed, encoding="utf-8")

html_path = root / "index.html"
html = html_path.read_text(encoding="utf-8")
embedded = json.dumps(animals, ensure_ascii=False)
html, n = re.subn(r"/\*ANIMALS\*/.*?/\*END\*/", lambda m: "/*ANIMALS*/" + embedded + "/*END*/", html, flags=re.S)
assert n == 1, "marker not found"
html_path.write_text(html, encoding="utf-8")
print(f"{len(animals)} animals -> seed.sql + index.html")
