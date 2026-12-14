-- Numo 1.4: accounts with a cloud copy of the progress, and the weekly league (bronze, silver, gold).
-- Run once in Supabase → SQL Editor (the whole file at once). Safe to run again.
-- Accounts are Supabase Auth users: the same e-mail and password work in Numo and in Mental Math.

-- ---------- 1. The cloud copy of the progress: only its owner can read or change it ----------
create table if not exists public.numo_progress (
  id uuid primary key references auth.users (id) on delete cascade,
  data jsonb not null,
  updated_at timestamptz not null default now()
);
alter table public.numo_progress enable row level security;

drop policy if exists "own progress read" on public.numo_progress;
create policy "own progress read" on public.numo_progress for select to authenticated using (auth.uid() = id);
drop policy if exists "own progress insert" on public.numo_progress;
create policy "own progress insert" on public.numo_progress for insert to authenticated with check (auth.uid() = id);
drop policy if exists "own progress update" on public.numo_progress;
create policy "own progress update" on public.numo_progress for update to authenticated using (auth.uid() = id) with check (auth.uid() = id);

-- ---------- 2. The weekly league: everyone may read it, each player writes only their own row ----------
create table if not exists public.numo_league (
  id uuid primary key references auth.users (id) on delete cascade,
  name text not null check (char_length(btrim(name)) between 2 and 16),
  week date not null,                                  -- the Monday of the week (Bishkek time)
  pts integer not null default 0 check (pts between 0 and 200000),
  tier smallint not null default 0 check (tier between 0 and 2),   -- 0 bronze, 1 silver, 2 gold
  updated_at timestamptz not null default now()
);
create index if not exists numo_league_tier_week on public.numo_league (tier, week, pts desc);
alter table public.numo_league enable row level security;

drop policy if exists "league is public" on public.numo_league;
create policy "league is public" on public.numo_league for select to anon, authenticated using (true);
drop policy if exists "own row insert" on public.numo_league;
create policy "own row insert" on public.numo_league for insert to authenticated with check (auth.uid() = id);
drop policy if exists "own row update" on public.numo_league;
create policy "own row update" on public.numo_league for update to authenticated using (auth.uid() = id) with check (auth.uid() = id);

-- only the weekly job may change a tier, and a row may only be for the current week
create or replace function public.numo_league_guard() returns trigger language plpgsql as $$
begin
  if coalesce(auth.role(), '') in ('authenticated', 'anon') then
    if tg_op = 'INSERT' then new.tier = 0; else new.tier = old.tier; end if;
    if new.week <> (date_trunc('week', now() at time zone 'Asia/Bishkek'))::date then
      raise exception 'not this week';
    end if;
  end if;
  new.updated_at = now();
  return new;
end $$;
drop trigger if exists numo_league_guard on public.numo_league;
create trigger numo_league_guard before insert or update on public.numo_league for each row execute function public.numo_league_guard();

-- Closes the week that just ended: in every tier the best go up, the last go down,
-- and a player who did not play at all that week goes one tier down.
create or replace function public.numo_close_week() returns void language plpgsql security definer set search_path = public as $$
declare
  last_week date := (date_trunc('week', now() at time zone 'Asia/Bishkek'))::date - 7;
begin
  with ranked as (
    select id,
           row_number() over (partition by tier order by pts desc) as r,
           count(*) over (partition by tier) as n
    from numo_league
    where week = last_week and pts > 0
  )
  update numo_league l
  set tier = least(2, greatest(0, l.tier
    + case when ranked.r <= least(3, ceil(ranked.n / 3.0)) then 1
           when ranked.n >= 5 and ranked.r > ranked.n - least(3, floor(ranked.n / 3.0)) then -1
           else 0 end))
  from ranked
  where l.id = ranked.id;

  update numo_league set tier = tier - 1 where tier > 0 and week < last_week;
end $$;
revoke all on function public.numo_close_week() from public, anon, authenticated;

-- every Monday at 00:10 in Bishkek (Sunday 18:10 UTC)
create extension if not exists pg_cron;
select cron.schedule('numo-close-week', '10 18 * * 0', 'select public.numo_close_week()');
