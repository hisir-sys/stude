-- Stude: public, read-only content schema.
--
-- The app has no login and stores nothing about students server-side. Everything
-- here is official or curated content. The anon key can only SELECT. All writes
-- (scraper, content pipeline) use the service-role key, which bypasses RLS.

create table if not exists public.subjects (
  id          text primary key,
  class       smallint not null check (class between 8 and 12),
  stream      text,                       -- null for classes 8-10
  name_en     text not null,
  name_hi     text not null
);

create table if not exists public.chapters (
  id          text primary key,
  subject_id  text not null references public.subjects(id) on delete cascade,
  ord         smallint not null,
  name_en     text not null,
  name_hi     text not null,
  avg_marks   numeric(5,2) not null default 0,   -- from paper_stats
  effort      smallint not null default 3 check (effort between 1 and 5)
);
create index if not exists chapters_subject_idx on public.chapters(subject_id, ord);

create table if not exists public.subtopics (
  id          text primary key,
  chapter_id  text not null references public.chapters(id) on delete cascade,
  ord         smallint not null,
  name_en     text not null,
  name_hi     text not null
);
create index if not exists subtopics_chapter_idx on public.subtopics(chapter_id, ord);

-- CBSE circulars. classes = [] means "general, show to everyone".
create table if not exists public.notices (
  id            bigint generated always as identity primary key,
  title         text not null,
  source_url    text not null,
  pdf_path      text,                          -- path inside the official-docs bucket
  classes       smallint[] not null default '{}',
  published_at  date,
  source_hash   text not null unique,          -- dedupe key (hash of source_url)
  created_at    timestamptz not null default now()
);
create index if not exists notices_recent_idx on public.notices(published_at desc, id desc);
create index if not exists notices_classes_idx on public.notices using gin (classes);

-- Official downloads: books, syllabus, sample papers, marking schemes, past papers.
create table if not exists public.documents (
  id          bigint generated always as identity primary key,
  kind        text not null check (kind in
                ('book','syllabus','sample_paper','marking_scheme','past_paper','support')),
  class       smallint not null check (class between 8 and 12),
  subject_id  text references public.subjects(id) on delete set null,
  title       text not null,
  language    text not null default 'en' check (language in ('en','hi')),
  file_path   text,                            -- path inside the official-docs bucket
  source_url  text not null,                   -- official origin, always shown in the app
  checked_at  timestamptz not null default now(),
  unique (source_url)
);
create index if not exists documents_lookup_idx on public.documents(class, kind, subject_id);

-- Aggregated question-paper numbers, produced offline.
create table if not exists public.paper_stats (
  chapter_id     text not null references public.chapters(id) on delete cascade,
  year           smallint not null,
  question_type  text not null,
  marks          numeric(5,2) not null,
  primary key (chapter_id, year, question_type)
);

-- Scraper health. Not readable by the app (no policy below).
create table if not exists public.scrape_runs (
  id           bigint generated always as identity primary key,
  ran_at       timestamptz not null default now(),
  ok           boolean not null,
  items_found  integer not null default 0,
  error        text
);

-- Row level security: public read on content, nothing else.
alter table public.subjects     enable row level security;
alter table public.chapters     enable row level security;
alter table public.subtopics    enable row level security;
alter table public.notices      enable row level security;
alter table public.documents    enable row level security;
alter table public.paper_stats  enable row level security;
alter table public.scrape_runs  enable row level security;

create policy "public read" on public.subjects    for select to anon, authenticated using (true);
create policy "public read" on public.chapters    for select to anon, authenticated using (true);
create policy "public read" on public.subtopics   for select to anon, authenticated using (true);
create policy "public read" on public.notices     for select to anon, authenticated using (true);
create policy "public read" on public.documents   for select to anon, authenticated using (true);
create policy "public read" on public.paper_stats for select to anon, authenticated using (true);
-- scrape_runs: RLS on, no policy -> only the service role can touch it.

-- Public bucket for official PDFs (read-only for the app; uploads via service role).
insert into storage.buckets (id, name, public)
values ('official-docs', 'official-docs', true)
on conflict (id) do nothing;
