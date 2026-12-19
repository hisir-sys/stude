// Scrapes official CBSE pages into the public content tables.
// Called on a schedule by pg_cron (see supabase/migrations/0002_scrape_cron.sql).
//   ?job=notices  circulars  -> notices
//   ?job=docs     sample papers, marking schemes, syllabus -> documents
// Rules: upsert only, never delete. A source that returns nothing is skipped and
// logged, so old data stays when a page changes or is down.
import { createClient } from "npm:@supabase/supabase-js@2";
import { parse } from "npm:node-html-parser@6.1.13";
import { classesFor } from "./classify.ts";

const UA = "StudeBot/1.0 (student study app; read-only; github.com/hisir-sys/stude)";
const sb = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);

const clean = (s: string) => s.replace(/\s+/g, " ").trim();
const dedupe = (s: string) => {
  const t = clean(s);
  const h = t.length / 2;
  return t.length % 2 === 0 && t.slice(0, h) === t.slice(h) ? t.slice(0, h) : t;
};
const MONTHS = ["january", "february", "march", "april", "may", "june", "july", "august", "september", "october", "november", "december"];
const abs = (href: string, base: string) => { try { return new URL(href.trim(), base).toString(); } catch { return ""; } };
const isPdf = (u: string) => /\.pdf$/i.test(u.split("?")[0]) && !/error\.pdf$/i.test(u);

async function sha256(s: string) {
  const d = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(s));
  return [...new Uint8Array(d)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

async function get(url: string) {
  const r = await fetch(url, { headers: { "User-Agent": UA }, signal: AbortSignal.timeout(25000) });
  if (!r.ok) throw new Error(`${url}: HTTP ${r.status}`);
  return await r.text();
}

// ---- notices ----------------------------------------------------------------
const NOTICE_SOURCES = ["https://cbseacademic.nic.in/circulars.html"];

async function parseNotices(html: string, base: string) {
  const rows: Record<string, unknown>[] = [];
  const seen = new Set<string>();
  for (const tr of parse(html).querySelectorAll("tr")) {
    const a = tr.querySelectorAll("a").find((x) => x.getAttribute("href") && clean(x.text));
    if (!a) continue;
    const url = abs(a.getAttribute("href")!, base);
    if (!url.startsWith("http") || seen.has(url)) continue;
    seen.add(url);
    const cells = tr.querySelectorAll("td").map((td) => dedupe(td.text));
    const mi = cells.map((c) => MONTHS.indexOf(c.toLowerCase())).find((i) => i >= 0);
    const ym = url.match(/\/(20\d\d)\//) ?? url.match(/\b(20\d\d)\b/);
    const title = clean(a.text);
    rows.push({
      title: title.slice(0, 500),
      source_url: url,
      pdf_path: null,
      classes: classesFor(title),
      published_at: mi !== undefined && ym ? `${ym[1]}-${String(mi + 1).padStart(2, "0")}-01` : null,
      source_hash: await sha256(url),
    });
  }
  return rows;
}

// ---- documents --------------------------------------------------------------
// CBSE publishes sample papers only for the board classes (10 and 12).
const SQP_PAGES: Record<number, string> = {
  10: "https://cbseacademic.nic.in/SQP_CLASSX_2026-27.html",
  12: "https://cbseacademic.nic.in/SQP_CLASSXII_2026-27.html",
};
const SYLLABUS_PAGE = "https://cbseacademic.nic.in/curriculum_2027.html";
const SECTIONS: Record<string, number[]> = { collapse3: [9], collapse2: [10], collapse1: [11, 12] };

function parseSqp(html: string, base: string, cls: number) {
  const out: Record<string, unknown>[] = [];
  for (const tr of parse(html).querySelectorAll("tr")) {
    const tds = tr.querySelectorAll("td");
    if (tds.length < 2) continue;
    const subject = clean(tds[0].text);
    if (!subject) continue;
    for (const a of tr.querySelectorAll("a")) {
      const href = abs(a.getAttribute("href") ?? "", base);
      if (!href || !isPdf(href)) continue;
      const ms = clean(a.text).toUpperCase() === "MS" || /-MS\.PDF$/i.test(href);
      out.push({
        kind: ms ? "marking_scheme" : "sample_paper", class: cls, language: "en", source_url: href,
        title: `${subject} ${ms ? "marking scheme" : "sample paper"} 2026-27`,
      });
    }
  }
  return out;
}

function parseSyllabus(html: string, base: string) {
  const out: Record<string, unknown>[] = [];
  const root = parse(html);
  for (const [id, classes] of Object.entries(SECTIONS)) {
    const sec = root.querySelector(`#${id}`);
    if (!sec) continue;
    for (const a of sec.querySelectorAll("a")) {
      const href = abs(a.getAttribute("href") ?? "", base);
      const subject = clean(a.text);
      if (!href || !isPdf(href) || !subject) continue;
      for (const c of classes) {
        out.push({
          kind: "syllabus", class: c, language: "en", title: `${subject} syllabus 2026-27`,
          source_url: classes.length === 1 ? href : `${href}#class${c}`,
        });
      }
    }
  }
  return out;
}

// ---- run --------------------------------------------------------------------
async function upsert(table: string, rows: Record<string, unknown>[], conflict: string) {
  for (let i = 0; i < rows.length; i += 200) {
    const { error } = await sb.from(table).upsert(rows.slice(i, i + 200), { onConflict: conflict });
    if (error) throw new Error(`${table}: ${error.message}`);
  }
}

async function runJob(job: string) {
  // Throttle: ignore calls that come within 5 minutes of the last run of this job.
  const { data: last } = await sb.from("scrape_runs").select("ran_at").eq("job", job)
    .order("ran_at", { ascending: false }).limit(1);
  if (last?.[0] && Date.now() - new Date(last[0].ran_at).getTime() < 5 * 60 * 1000) {
    return { skipped: "ran recently" };
  }

  const problems: string[] = [];
  let rows: Record<string, unknown>[] = [];
  const jobs: [string, string, (h: string) => Promise<Record<string, unknown>[]> | Record<string, unknown>[]][] =
    job === "notices"
      ? NOTICE_SOURCES.map((u) => [u, u, (h: string) => parseNotices(h, u)] as [string, string, (h: string) => Promise<Record<string, unknown>[]>])
      : [
        ...Object.entries(SQP_PAGES).map(([c, u]) => [`sqp ${c}`, u, (h: string) => parseSqp(h, u, Number(c))] as [string, string, (h: string) => Record<string, unknown>[]]),
        ["syllabus", SYLLABUS_PAGE, (h: string) => parseSyllabus(h, SYLLABUS_PAGE)],
      ];
  for (const [name, url, fn] of jobs) {
    try {
      const got = await fn(await get(url));
      if (!got.length) problems.push(`${name}: no rows (layout changed?)`);
      rows = rows.concat(got);
    } catch (e) {
      problems.push(`${name}: ${(e as Error).message}`);
    }
  }

  const table = job === "notices" ? "notices" : "documents";
  const conflict = job === "notices" ? "source_hash" : "source_url";
  const unique = [...new Map(rows.map((r) => [r[conflict], r])).values()];
  let ok = unique.length > 0;
  if (ok) {
    // Guard against a broken page: never accept far fewer rows than we hold.
    const { count } = await sb.from(table).select("*", { count: "exact", head: true });
    if ((count ?? 0) > 20 && table === "notices" && unique.length < (count ?? 0) * 0.5) {
      ok = false;
      problems.push(`suspicious: found ${unique.length}, hold ${count}`);
    }
  }
  if (ok) {
    try { await upsert(table, unique, conflict); } catch (e) { ok = false; problems.push((e as Error).message); }
  }
  await sb.from("scrape_runs").insert({
    job, ok: ok && problems.length === 0, items_found: unique.length, error: problems.join("; ") || null,
  });
  return { job, found: unique.length, wrote: ok, problems };
}

// ---- chapter PDFs (NCERT) -------------------------------------------------
// NCERT chapter files are <code>NN.pdf (NN restarts at 01 per part). We probe
// which files exist, and attach them to our chapters only when the number of
// files found equals the number of chapters we hold for that subject.
const NCERT = "https://ncert.nic.in/textbook/pdf/";
const BOOKS: Record<string, string[]> = {
  "8-math": ["hegp1", "hegp2"], "8-science": ["hecu1"],
  "9-math": ["iemh1"], "9-science": ["iesc1"],
  "10-math": ["jemh1"], "10-science": ["jesc1"],
  "11-physics": ["keph1", "keph2"], "11-chemistry": ["kech1", "kech2"], "11-math": ["kemh1"],
  "11-biology": ["kebo1"], "11-accountancy": ["keac1", "keac2"], "11-business": ["kebs1", "kebs2"],
  "11-economics": ["keec1", "keec2"],
  "12-physics": ["leph1", "leph2"], "12-chemistry": ["lech1", "lech2"], "12-math": ["lemh1", "lemh2"],
  "12-biology": ["lebo1"], "12-accountancy": ["leac1", "leac2"], "12-business": ["lebs1", "lebs2"],
  "12-economics": ["leec1", "leec2"],
};

async function pdfExists(url: string) {
  try {
    const r = await fetch(url, { headers: { Range: "bytes=0-0", "User-Agent": UA }, signal: AbortSignal.timeout(15000) });
    await r.body?.cancel();
    return (r.status === 200 || r.status === 206) && (r.headers.get("content-type") ?? "").includes("pdf");
  } catch { return false; }
}

async function runChapters() {
  const job = "chapters";
  const { data: last } = await sb.from("scrape_runs").select("ran_at").eq("job", job)
    .order("ran_at", { ascending: false }).limit(1);
  if (last?.[0] && Date.now() - new Date(last[0].ran_at).getTime() < 5 * 60 * 1000) return { skipped: "ran recently" };
  const rows: Record<string, unknown>[] = [];
  const notes: string[] = [];
  for (const [sid, codes] of Object.entries(BOOKS)) {
    const urls: string[] = [];
    for (const code of codes) {
      for (let n = 1; n <= 30; n++) {
        const u = `${NCERT}${code}${String(n).padStart(2, "0")}.pdf`;
        if (!(await pdfExists(u))) break;
        urls.push(u);
      }
    }
    const { data: chs } = await sb.from("chapters").select("id,name_en,ord").eq("subject_id", sid).order("ord");
    if (!urls.length) { notes.push(`${sid}: no files found`); continue; }
    if (!chs || chs.length !== urls.length) { notes.push(`${sid}: ${urls.length} files vs ${chs?.length ?? 0} chapters, not linked`); continue; }
    chs.forEach((c, i) => rows.push({
      kind: "chapter", class: Number(sid.split("-")[0]), subject_id: sid, chapter_id: c.id,
      title: `Ch ${i + 1}. ${c.name_en}`, language: "en", source_url: urls[i], checked_at: new Date().toISOString(),
    }));
  }
  let ok = rows.length > 0;
  if (ok) { try { await upsert("documents", rows, "source_url"); } catch (e) { ok = false; notes.push((e as Error).message); } }
  await sb.from("scrape_runs").insert({ job, ok, items_found: rows.length, error: notes.join("; ").slice(0, 900) || null });
  return { job, linked: rows.length, wrote: ok, notes };
}

Deno.serve(async (req) => {
  const job = new URL(req.url).searchParams.get("job") ?? "notices";
  if (job !== "notices" && job !== "docs" && job !== "chapters") return new Response("unknown job", { status: 400 });
  try {
    return Response.json(job === "chapters" ? await runChapters() : await runJob(job));
  } catch (e) {
    return Response.json({ error: (e as Error).message }, { status: 500 });
  }
});
