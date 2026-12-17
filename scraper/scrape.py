"""CBSE circulars -> Supabase `notices`.

Safety rules (the app must never lose data because the site changed):
  * Only upserts. Never deletes rows.
  * If the page yields no rows, or far fewer than we already hold, the run is
    recorded as failed and nothing is written.
  * Every run is logged in `scrape_runs` (service role only).

Env: SUPABASE_URL, SUPABASE_SERVICE_KEY (service role, keep in CI secrets).
Run:  python scrape.py            # writes
      python scrape.py --dry-run  # prints what it would write
"""
import argparse
import hashlib
import os
import re
import sys
from datetime import date
from urllib.parse import urljoin

import requests
from bs4 import BeautifulSoup

from classify import classes_for

SOURCES = ["https://cbseacademic.nic.in/circulars.html"]
UA = "StudeBot/1.0 (student study app; read-only; contact via repo hisir-sys/stude)"
MONTHS = {m: i + 1 for i, m in enumerate(
    ["january", "february", "march", "april", "may", "june", "july",
     "august", "september", "october", "november", "december"])}


def clean(text: str) -> str:
    return re.sub(r"\s+", " ", text).strip()


def dedupe_cell(text: str) -> str:
    """The site repeats cell text ("DecemberDecember", "136136")."""
    t = clean(text)
    half = len(t) // 2
    return t[:half] if len(t) % 2 == 0 and t[:half] == t[half:] else t


def parse(html: str, base: str) -> list:
    soup = BeautifulSoup(html, "html.parser")
    rows, seen = [], set()
    for tr in soup.select("tr"):
        link = None
        for a in tr.find_all("a", href=True):
            if clean(a.get_text()):
                link = a
                break
        if link is None:
            continue
        url = urljoin(base, link["href"].strip())
        if not url.lower().startswith("http") or url in seen:
            continue
        cells = [dedupe_cell(td.get_text(" ")) for td in tr.find_all("td")]
        month = next((MONTHS[c.lower()] for c in cells if c.lower() in MONTHS), None)
        ym = re.search(r"/(20\d\d)/", url) or re.search(r"\b(20\d\d)\b", url)
        published = None
        if month and ym:
            published = date(int(ym.group(1)), month, 1).isoformat()
        title = clean(link.get_text(" "))
        seen.add(url)
        rows.append({
            "title": title[:500],
            "source_url": url,
            "pdf_path": None,
            "classes": classes_for(title),
            "published_at": published,
            "source_hash": hashlib.sha256(url.encode()).hexdigest(),
        })
    return rows


def sb(path, key, base):
    return {"url": f"{base}/rest/v1/{path}",
            "headers": {"apikey": key, "Authorization": f"Bearer {key}",
                        "Content-Type": "application/json"}}


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry-run", action="store_true")
    args = ap.parse_args()
    base = os.environ.get("SUPABASE_URL", "").rstrip("/")
    key = os.environ.get("SUPABASE_SERVICE_KEY", "")
    if not args.dry_run and not (base and key):
        print("SUPABASE_URL / SUPABASE_SERVICE_KEY missing", file=sys.stderr)
        return 2

    rows, error = [], None
    for src in SOURCES:
        try:
            r = requests.get(src, headers={"User-Agent": UA}, timeout=30)
            r.raise_for_status()
            rows += parse(r.text, src)
        except Exception as e:  # keep going, record below
            error = f"{src}: {e}"

    existing = 0
    if base and key:
        try:
            q = sb("notices?select=id", key, base)
            q["headers"]["Prefer"] = "count=exact"
            q["headers"]["Range"] = "0-0"
            resp = requests.get(q["url"], headers=q["headers"], timeout=30)
            existing = int(resp.headers.get("content-range", "0/0").split("/")[-1] or 0)
        except Exception:
            pass

    ok = bool(rows) and error is None and not (existing > 20 and len(rows) < existing * 0.5)
    if not ok and error is None:
        error = f"suspicious result: found {len(rows)}, already hold {existing}"

    if args.dry_run:
        print(f"found {len(rows)} rows; ok={ok}; error={error}")
        for row in rows[:10]:
            print(row["published_at"], row["classes"], row["title"][:80])
        return 0 if ok else 1

    if ok:
        for i in range(0, len(rows), 200):
            q = sb("notices?on_conflict=source_hash", key, base)
            q["headers"]["Prefer"] = "resolution=merge-duplicates,return=minimal"
            r = requests.post(q["url"], headers=q["headers"], json=rows[i:i + 200], timeout=60)
            if r.status_code >= 300:
                ok, error = False, f"upsert failed {r.status_code}: {r.text[:200]}"
                break

    q = sb("scrape_runs", key, base)
    q["headers"]["Prefer"] = "return=minimal"
    requests.post(q["url"], headers=q["headers"], timeout=30,
                  json={"ok": ok, "items_found": len(rows), "error": error})
    print(f"ok={ok} found={len(rows)} error={error}")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
