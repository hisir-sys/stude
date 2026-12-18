-- Scheduled scraping runs inside Supabase: pg_cron calls the `scrape` edge
-- function, which holds the service role itself. Nothing secret lives here;
-- the bearer token below is the public, read-only anon key.
alter table public.scrape_runs add column if not exists job text;
create index if not exists scrape_runs_job_idx on public.scrape_runs(job, ran_at desc);
create extension if not exists pg_cron;
create extension if not exists pg_net;
-- notices: every 15 minutes
--   select cron.schedule('scrape-notices','*/15 * * * *', $$ select net.http_post(url := '<project>/functions/v1/scrape?job=notices', headers := '{"Authorization":"Bearer <anon key>"}'::jsonb, body := '{}'::jsonb) $$);
-- documents (sample papers, marking schemes, syllabus): hourly
--   select cron.schedule('scrape-docs','7 * * * *', ... ?job=docs ...);
-- Both jobs are already scheduled on the live project.
