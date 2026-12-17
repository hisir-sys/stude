"""Upserts supabase/seed/seed.json into Supabase through the REST API.
Env: SUPABASE_URL, SUPABASE_SERVICE_KEY. Safe to re-run (upsert only)."""
import json, os, pathlib, sys
import requests

base = os.environ["SUPABASE_URL"].rstrip("/")
key = os.environ["SUPABASE_SERVICE_KEY"]
seed = json.load(open(pathlib.Path(__file__).parent.parent / "supabase" / "seed" / "seed.json"))
conflict = {"subjects": "id", "chapters": "id", "subtopics": "id", "documents": "source_url"}
h = {"apikey": key, "Authorization": f"Bearer {key}", "Content-Type": "application/json",
     "Prefer": "resolution=merge-duplicates,return=minimal"}
for table in ("subjects", "chapters", "subtopics", "documents"):
    rows = seed[table]
    for i in range(0, len(rows), 500):
        r = requests.post(f"{base}/rest/v1/{table}?on_conflict={conflict[table]}",
                          headers=h, json=rows[i:i + 500], timeout=60)
        if r.status_code >= 300:
            sys.exit(f"{table}: {r.status_code} {r.text[:300]}")
    print(table, len(rows))
