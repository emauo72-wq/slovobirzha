-- Run this first in the Supabase SQL Editor.
create table if not exists public.author_assets (
  id text primary key,
  asset jsonb not null check (jsonb_typeof(asset) = 'object'),
  created_at timestamptz not null default now()
);

create table if not exists public.word_exchange_authors (
  user_id uuid primary key references auth.users(id) on delete cascade
);

create table if not exists public.market_clock (
  id integer primary key check (id = 1),
  year integer not null check (year between 1990 and 2026),
  next_auto_at timestamptz not null,
  next_rare_at timestamptz not null,
  rare_index integer not null default 0 check (rare_index >= 0),
  updated_at timestamptz not null default now()
);

insert into public.market_clock (id, year, next_auto_at, next_rare_at, rare_index)
values (1, 1990, now() + interval '5 minutes', now() + interval '1 hour', 0)
on conflict (id) do nothing;

alter table public.author_assets enable row level security;
alter table public.word_exchange_authors enable row level security;
alter table public.market_clock enable row level security;

revoke all on public.word_exchange_authors from anon, authenticated;
grant select on public.author_assets to anon, authenticated;
grant insert, update, delete on public.author_assets to authenticated;
grant select on public.market_clock to anon, authenticated;
grant update on public.market_clock to authenticated;

create or replace function public.is_word_exchange_author()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.word_exchange_authors as allowed_author
    where allowed_author.user_id = (select auth.uid())
  );
$$;

revoke all on function public.is_word_exchange_author() from public, anon;
grant execute on function public.is_word_exchange_author() to authenticated;

drop policy if exists "Anyone can read author assets" on public.author_assets;
create policy "Anyone can read author assets"
  on public.author_assets for select to anon, authenticated
  using (true);

drop policy if exists "Only registered owner can add author assets" on public.author_assets;
create policy "Only registered owner can add author assets"
  on public.author_assets for insert to authenticated
  with check ((select public.is_word_exchange_author()));

drop policy if exists "Only registered owner can edit author assets" on public.author_assets;
create policy "Only registered owner can edit author assets"
  on public.author_assets for update to authenticated
  using ((select public.is_word_exchange_author()))
  with check ((select public.is_word_exchange_author()));

drop policy if exists "Only registered owner can remove author assets" on public.author_assets;
create policy "Only registered owner can remove author assets"
  on public.author_assets for delete to authenticated
  using ((select public.is_word_exchange_author()));

drop policy if exists "Anyone can read the market clock" on public.market_clock;
create policy "Anyone can read the market clock"
  on public.market_clock for select to anon, authenticated
  using (true);

drop policy if exists "Only registered owner can set the market year" on public.market_clock;
create policy "Only registered owner can set the market year"
  on public.market_clock for update to authenticated
  using ((select public.is_word_exchange_author()))
  with check ((select public.is_word_exchange_author()));

-- After you register on the website, copy the account ID shown under the email
-- and run this separately, replacing the UUID with your own ID:
-- insert into public.word_exchange_authors (user_id)
-- values ('PASTE-YOUR-ACCOUNT-ID-HERE'::uuid)
-- on conflict do nothing;