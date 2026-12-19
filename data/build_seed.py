"""Builds supabase seed SQL from data/content/*.json (official CBSE/NCERT data
extracted from the syllabus PDFs). Output: supabase/seed/*.sql chunks.

avg_marks is the unit's printed marks split evenly across the chapters of that
unit. It is an estimate of weightage, not a real per-chapter average; the app
labels it that way until paper-trend reports replace it (paper_stats).
effort (1-5) comes from how many sub-topics the syllabus lists for a chapter.
"""
import json
import pathlib
from collections import Counter

HERE = pathlib.Path(__file__).parent
OUT = HERE.parent / "supabase" / "seed"
OUT.mkdir(parents=True, exist_ok=True)


def q(s):
    return "NULL" if s is None else "'" + str(s).replace("'", "''") + "'"


def effort(n_topics, all_counts):
    if n_topics == 0:
        return 3
    ranked = sorted(all_counts)
    pos = sum(1 for c in ranked if c <= n_topics) / len(ranked)
    return max(1, min(5, 1 + int(pos * 5 - 1e-9)))


HINDI = {}
_hp = HERE / "content" / "hindi_names.json"
if _hp.exists():
    HINDI = json.load(open(_hp)).get("chapters", {})

stmts = {"subjects": [], "chapters": [], "subtopics": [], "documents": []}
recs = {"subjects": [], "chapters": [], "subtopics": [], "documents": []}
subject_ids = set()

for f in sorted(HERE.glob("content/class*.json")):
    d = json.load(open(f))
    cls = d["class"]
    for s in d["subjects"]:
        sid = f"{cls}-{s['id']}"
        stream = s.get("stream")
        stream = None if stream in (None, "all", "") else stream
        name = s["name"]
        subject_ids.add(sid)
        recs["subjects"].append(dict(id=sid, **{"class": cls}, stream=stream, name_en=name, name_hi=s.get("name_hi") or name))
        stmts["subjects"].append(
            f"({q(sid)},{cls},{q(stream)},{q(name)},{q(s.get('name_hi') or name)})")
        chs = s["chapters"]
        per_unit = Counter(c.get("unit") for c in chs)
        counts = [len(c.get("topics") or []) for c in chs]
        for i, c in enumerate(chs, 1):
            cid = f"{sid}-{i:02d}"
            um = c.get("unit_marks") or 0
            avg = round(um / per_unit[c.get("unit")], 2) if um else 0
            eff = effort(len(c.get("topics") or []), counts)
            recs["chapters"].append(dict(id=cid, subject_id=sid, ord=i, name_en=c["name"], name_hi=HINDI.get(cid, c["name"]), avg_marks=avg, effort=eff))
            stmts["chapters"].append(
                f"({q(cid)},{q(sid)},{i},{q(c['name'])},{q(HINDI.get(cid, c['name']))},{avg},{eff})")
            for j, t in enumerate(c.get("topics") or [], 1):
                recs["subtopics"].append(dict(id=f"{cid}-{j:02d}", chapter_id=cid, ord=j, name_en=t, name_hi=t))
                stmts["subtopics"].append(
                    f"({q(f'{cid}-{j:02d}')},{q(cid)},{j},{q(t)},{q(t)})")
        if s.get("pdf_url"):
            recs["documents"].append(dict(kind="syllabus", **{"class": cls}, subject_id=sid, title=name + " syllabus 2026-27", language="en", source_url=s["pdf_url"] + "#class" + str(cls)))
            stmts["documents"].append(
                f"('syllabus',{cls},{q(sid)},{q(name + ' syllabus 2026-27')},'en',NULL,{q(s['pdf_url'] + '#class' + str(cls))})")

books = json.load(open(HERE / "content" / "books.json"))["books"]
for b in books:
    sid = f"{b['class']}-{b['subject_id']}" if b.get("subject_id") else None
    sid = sid if sid in subject_ids else None
    label = "contents" if b.get("kind") == "front_matter_toc" else ""
    title = f"{b['title']} {('(' + label + ')') if label else ''}".strip()
    recs["documents"].append(dict(kind="book", **{"class": b["class"]}, subject_id=sid, title=title, language=b.get("language", "en"), source_url=b["url"]))
    stmts["documents"].append(
        f"('book',{b['class']},{q(sid)},{q(title)},{q(b.get('language', 'en'))},NULL,{q(b['url'])})")
for c in range(8, 13):
    recs["documents"].append(dict(kind="book", **{"class": c}, subject_id=None, title="NCERT textbooks, all subjects (official site)", language="en", source_url=f"https://ncert.nic.in/textbook.php#class{c}"))
    stmts["documents"].append(
        f"('book',{c},NULL,'NCERT textbooks, all subjects (official site)','en',NULL,"
        f"'https://ncert.nic.in/textbook.php#class{c}')")

HEAD = {
    "subjects": "insert into public.subjects (id,class,stream,name_en,name_hi) values\n",
    "chapters": "insert into public.chapters (id,subject_id,ord,name_en,name_hi,avg_marks,effort) values\n",
    "subtopics": "insert into public.subtopics (id,chapter_id,ord,name_en,name_hi) values\n",
    "documents": "insert into public.documents (kind,class,subject_id,title,language,file_path,source_url) values\n",
}
TAIL = {
    "subjects": "\non conflict (id) do update set name_en=excluded.name_en,name_hi=excluded.name_hi,stream=excluded.stream;",
    "chapters": "\non conflict (id) do update set name_en=excluded.name_en,avg_marks=excluded.avg_marks,effort=excluded.effort,ord=excluded.ord;",
    "subtopics": "\non conflict (id) do update set name_en=excluded.name_en,ord=excluded.ord;",
    "documents": "\non conflict (source_url) do update set title=excluded.title,subject_id=excluded.subject_id,checked_at=now();",
}
for old in OUT.glob("*.sql"):
    old.unlink()
n = 0
for kind in ("subjects", "chapters", "subtopics", "documents"):
    rows = stmts[kind]
    for i in range(0, len(rows), 600):
        n += 1
        (OUT / f"{n:02d}_{kind}.sql").write_text(
            HEAD[kind] + ",\n".join(rows[i:i + 600]) + TAIL[kind] + "\n")
    print(kind, len(rows))

(OUT / "seed.json").write_text(json.dumps(recs, ensure_ascii=False))
