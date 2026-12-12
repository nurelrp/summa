-- Leaderboard for «Сумма»: run once in Supabase → SQL Editor.
-- The browser and the app use only the public (anon) key: they may read the table and add a row, nothing else.

create table if not exists public.scores (
  id bigint generated always as identity primary key,
  mode text not null check (mode in ('marathon', 'endless', 'daily')),
  day date not null default (now() at time zone 'Asia/Bishkek')::date,
  name text not null check (char_length(btrim(name)) between 2 and 16),
  score integer not null check (score between 1 and 500000),
  created_at timestamptz not null default now()
);

create index if not exists scores_mode_score on public.scores (mode, score desc);
create index if not exists scores_daily on public.scores (day, score desc) where mode = 'daily';

alter table public.scores enable row level security;

drop policy if exists "anyone can read scores" on public.scores;
create policy "anyone can read scores" on public.scores
  for select to anon, authenticated using (true);

-- a new row must be for today, so nobody can fill in old days
drop policy if exists "anyone can add a score" on public.scores;
create policy "anyone can add a score" on public.scores
  for insert to anon, authenticated
  with check (day = (now() at time zone 'Asia/Bishkek')::date);

-- the same name may not flood the table: at most 30 rows a day per name and mode
create or replace function public.scores_limit() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if (select count(*) from public.scores where name = new.name and mode = new.mode and day = new.day) >= 30 then
    raise exception 'too many scores today';
  end if;
  return new;
end $$;

drop trigger if exists scores_limit on public.scores;
create trigger scores_limit before insert on public.scores
  for each row execute function public.scores_limit();
