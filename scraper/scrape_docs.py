"""CBSE sample papers, marking schemes and syllabus -> Supabase `documents`.

Same safety rules as scrape.py: upsert only, never delete, and a source that
returns nothing is skipped (and logged) so old rows stay.
"""
import os
import re
import sys
from urllib.parse import urljoin

import requests
from bs4 import BeautifulSoup

from scrape import UA, clean, sb

SQP_PAGES = {
    9: "https://cbseacademic.nic.in/SQP_CLASSIX_2026-27.html",
    10: "https://cbseacademic.nic.in/SQP_CLASSX_2026-27.html",
    11: "https://cbseacademic.nic.in/SQP_CLASSXI_2026-27.html",
    12: "https://cbseacademic.nic.in/SQP_CLASSXII_2026-27.html",
}
SYLLABUS_PAGE = "https://cbseacademic.nic.in/curriculum_2027.html"
# Section ids on the syllabus page -> classes. XI-XII share one section.
SYLLABUS_SECTIONS = {"collapse3": [9], "collapse2": [10], "collapse1": [11, 12]}


def _ok_pdf(href: str) -> bool:
    return href.lower().split("?")[0].endswith(".pdf") and not href.lower().endswith("error.pdf")


def parse_sqp(html: str, base: str, cls: int) -> list:
    """Rows are `| **Subject** | SQP link | MS link |`."""
    soup = BeautifulSoup(html, "html.parser")
    out = []
    for tr in soup.select("tr"):
        tds = tr.find_all("td")
        if len(tds) < 2:
            continue
        subject = clean(tds[0].get_text(" "))
        if not subject:
            continue
        for a in tr.find_all("a", href=True):
            href = urljoin(base, a["href"].strip())
            if not _ok_pdf(href):
                continue
            label = clean(a.get_text()).upper()
            is_ms = label == "MS" or href.upper().endswith("-MS.PDF")
            out.append({
                "kind": "marking_scheme" if is_ms else "sample_paper",
                "class": cls,
                "title": f"{subject} {'marking scheme' if is_ms else 'sample paper'} 2026-27",
                "language": "en",
                "source_url": href,
            })
    return out


def parse_syllabus(html: str, base: str) -> list:
    soup = BeautifulSoup(html, "html.parser")
    out = []
    for sec_id, classes in SYLLABUS_SECTIONS.items():
        sec = soup.find(id=sec_id)
        if sec is None:
            continue
        for a in sec.find_all("a", href=True):
            href = urljoin(base, a["href"].strip())
            if not _ok_pdf(href):
                continue
            subject = clean(a.get_text(" "))
            if not subject:
                continue
            for c in classes:
                # Classes 11 and 12 share a file; a fragment keeps the rows unique.
                url = href if len(classes) == 1 else f"{href}#class{c}"
                out.append({
                    "kind": "syllabus",
                    "class": c,
                    "title": f"{subject} syllabus 2026-27",
                    "language": "en",
                    "source_url": url,
                })
    return out


def fetch(url: str) -> str:
    r = requests.get(url, headers={"User-Agent": UA}, timeout=30)
    r.raise_for_status()
    return r.text


def main() -> int:
    dry = "--dry-run" in sys.argv
    base = os.environ.get("SUPABASE_URL", "").rstrip("/")
    key = os.environ.get("SUPABASE_SERVICE_KEY", "")
    if not dry and not (base and key):
        print("SUPABASE_URL / SUPABASE_SERVICE_KEY missing", file=sys.stderr)
        return 2

    rows, errors = [], []
    jobs = [(f"sqp class {c}", u, lambda h, u=u, c=c: parse_sqp(h, u, c)) for c, u in SQP_PAGES.items()]
    jobs.append(("syllabus", SYLLABUS_PAGE, lambda h: parse_syllabus(h, SYLLABUS_PAGE)))
    for name, url, fn in jobs:
        try:
            got = fn(fetch(url))
            if not got:
                errors.append(f"{name}: no rows (layout changed?)")
            rows += got
        except Exception as e:
            errors.append(f"{name}: {e}")

    # de-duplicate on the unique key
    rows = list({r["source_url"]: r for r in rows}.values())
    print(f"found {len(rows)} documents; problems: {errors or 'none'}")
    if dry:
        for r in rows[:10]:
            print(r["class"], r["kind"], r["title"])
        return 0 if rows else 1
    if not rows:
        return 1

    ok = True
    for i in range(0, len(rows), 200):
        q = sb("documents?on_conflict=source_url", key, base)
        q["headers"]["Prefer"] = "resolution=merge-duplicates,return=minimal"
        r = requests.post(q["url"], headers=q["headers"], json=rows[i:i + 200], timeout=60)
        if r.status_code >= 300:
            ok = False
            errors.append(f"upsert {r.status_code}: {r.text[:200]}")
            break
    q = sb("scrape_runs", key, base)
    q["headers"]["Prefer"] = "return=minimal"
    requests.post(q["url"], headers=q["headers"], timeout=30,
                  json={"ok": ok and not errors, "items_found": len(rows),
                        "error": "; ".join(errors) or None})
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
