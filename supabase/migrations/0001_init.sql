-- Backline: initial schema
-- Run this in the Supabase SQL editor (or with `supabase db push`).

-- ---------------------------------------------------------------------------
-- Lookup tables
-- ---------------------------------------------------------------------------

create table public.genres (
  id serial primary key,
  name text not null unique,
  parent_id int references public.genres (id)
);

create table public.instruments (
  id serial primary key,
  name text not null unique
);

-- ---------------------------------------------------------------------------
-- Musicians
-- ---------------------------------------------------------------------------

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text not null default '',
  bio text not null default '',
  city text not null default '',
  lat double precision,
  lng double precision,
  travel_radius_mi int not null default 25 check (travel_radius_mi between 1 and 500),
  looking_for text not null default '' check (char_length(looking_for) <= 120),
  -- any of: gigs, jams, recording, touring, lessons
  availability text[] not null default '{}',
  media_links text[] not null default '{}',
  avatar_url text,
  years_playing int check (years_playing between 0 and 90),
  influences text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.profile_genres (
  profile_id uuid references public.profiles (id) on delete cascade,
  genre_id int references public.genres (id) on delete cascade,
  primary key (profile_id, genre_id)
);

create table public.profile_instruments (
  profile_id uuid references public.profiles (id) on delete cascade,
  instrument_id int references public.instruments (id) on delete cascade,
  skill smallint not null default 3 check (skill between 1 and 5),
  primary key (profile_id, instrument_id)
);

-- Create an empty profile automatically when someone signs up.
create function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, display_name)
  values (new.id, coalesce(new.raw_user_meta_data ->> 'full_name', split_part(new.email, '@', 1)));
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

create function public.touch_updated_at() returns trigger
language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger profiles_touch before update on public.profiles
  for each row execute function public.touch_updated_at();

-- ---------------------------------------------------------------------------
-- Venues
-- ---------------------------------------------------------------------------

create table public.venues (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  venue_type text not null default 'bar'
    check (venue_type in ('bar', 'club', 'theater', 'brewery', 'coffee shop', 'restaurant', 'festival', 'other')),
  address text not null default '',
  city text not null,
  state text not null default 'TX',
  lat double precision,
  lng double precision,
  capacity int check (capacity > 0),
  all_ages boolean,
  pay_model text check (pay_model in ('door split', 'guarantee', 'tips', 'pay to play', 'varies')),
  has_pa boolean,
  has_backline boolean,
  has_sound_engineer boolean,
  stage_notes text not null default '',
  booking_info text not null default '',
  website text,
  claimed_by uuid references auth.users (id) on delete set null,
  is_sample boolean not null default false,
  created_at timestamptz not null default now()
);

create table public.venue_genres (
  venue_id uuid references public.venues (id) on delete cascade,
  genre_id int references public.genres (id) on delete cascade,
  primary key (venue_id, genre_id)
);

-- ---------------------------------------------------------------------------
-- Messaging and safety
-- ---------------------------------------------------------------------------

create table public.blocks (
  blocker_id uuid references auth.users (id) on delete cascade,
  blocked_id uuid references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id)
);

create table public.messages (
  id bigint generated always as identity primary key,
  sender_id uuid not null references auth.users (id) on delete cascade,
  recipient_id uuid not null references auth.users (id) on delete cascade,
  body text not null check (char_length(body) between 1 and 4000),
  created_at timestamptz not null default now(),
  read_at timestamptz,
  check (sender_id <> recipient_id)
);

create index messages_pair_idx on public.messages (least(sender_id, recipient_id), greatest(sender_id, recipient_id), created_at);
create index messages_recipient_idx on public.messages (recipient_id, read_at);

create table public.reports (
  id bigint generated always as identity primary key,
  reporter_id uuid not null references auth.users (id) on delete cascade,
  target_profile_id uuid references public.profiles (id) on delete cascade,
  target_venue_id uuid references public.venues (id) on delete cascade,
  reason text not null check (char_length(reason) between 1 and 1000),
  created_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- Row-level security
-- ---------------------------------------------------------------------------

alter table public.genres enable row level security;
alter table public.instruments enable row level security;
alter table public.profiles enable row level security;
alter table public.profile_genres enable row level security;
alter table public.profile_instruments enable row level security;
alter table public.venues enable row level security;
alter table public.venue_genres enable row level security;
alter table public.blocks enable row level security;
alter table public.messages enable row level security;
alter table public.reports enable row level security;

-- Public read
create policy "genres are public" on public.genres for select using (true);
create policy "instruments are public" on public.instruments for select using (true);
create policy "profiles are public" on public.profiles for select using (true);
create policy "profile genres are public" on public.profile_genres for select using (true);
create policy "profile instruments are public" on public.profile_instruments for select using (true);
create policy "venues are public" on public.venues for select using (true);
create policy "venue genres are public" on public.venue_genres for select using (true);

-- Musicians edit only their own profile
create policy "edit own profile" on public.profiles for update using (auth.uid() = id) with check (auth.uid() = id);
create policy "own genres insert" on public.profile_genres for insert with check (auth.uid() = profile_id);
create policy "own genres delete" on public.profile_genres for delete using (auth.uid() = profile_id);
create policy "own instruments insert" on public.profile_instruments for insert with check (auth.uid() = profile_id);
create policy "own instruments update" on public.profile_instruments for update using (auth.uid() = profile_id);
create policy "own instruments delete" on public.profile_instruments for delete using (auth.uid() = profile_id);

-- Venue owners edit the venue they have claimed (claiming itself is done by an admin in Phase 2)
create policy "claimed venue edit" on public.venues for update using (auth.uid() = claimed_by) with check (auth.uid() = claimed_by);

-- Blocks
create policy "see own blocks" on public.blocks for select using (auth.uid() = blocker_id);
create policy "add own blocks" on public.blocks for insert with check (auth.uid() = blocker_id);
create policy "remove own blocks" on public.blocks for delete using (auth.uid() = blocker_id);

-- Messages: only the two people in a conversation can read; can't message someone who blocked you
create policy "read own messages" on public.messages for select
  using (auth.uid() in (sender_id, recipient_id));
create policy "send messages" on public.messages for insert
  with check (
    auth.uid() = sender_id
    and not exists (
      select 1 from public.blocks b
      where b.blocker_id = recipient_id and b.blocked_id = sender_id
    )
  );
create policy "mark received read" on public.messages for update
  using (auth.uid() = recipient_id) with check (auth.uid() = recipient_id);

-- Reports: anyone signed in can file one; only admins (service role) read them
create policy "file reports" on public.reports for insert with check (auth.uid() = reporter_id);

-- Realtime for live chat
alter publication supabase_realtime add table public.messages;

-- ---------------------------------------------------------------------------
-- Matching
-- ---------------------------------------------------------------------------

-- Distance in miles between two points (haversine). Good enough for city-scale search.
create function public.miles_between(lat1 double precision, lng1 double precision, lat2 double precision, lng2 double precision)
returns double precision language sql immutable as $$
  select 3958.8 * 2 * asin(sqrt(
    power(sin(radians(lat2 - lat1) / 2), 2) +
    cos(radians(lat1)) * cos(radians(lat2)) * power(sin(radians(lng2 - lng1) / 2), 2)
  ));
$$;

-- Genre fit between two sets of genre ids, 0..1.
-- An exact match counts 1, a shared parent genre (e.g. Thrash and Doom under Metal) counts 0.5.
create function public.genre_fit(a int[], b int[])
returns double precision language sql stable as $$
  with a_g as (select g.id, coalesce(g.parent_id, g.id) as fam from public.genres g where g.id = any(a)),
       b_g as (select g.id, coalesce(g.parent_id, g.id) as fam from public.genres g where g.id = any(b)),
       per_a as (
         select a_g.id,
                max(case when a_g.id = b_g.id then 1.0 when a_g.fam = b_g.fam then 0.5 else 0 end) as s
         from a_g cross join b_g group by a_g.id
       )
  select case when coalesce(array_length(a, 1), 0) = 0 or coalesce(array_length(b, 1), 0) = 0 then 0
              else least(1.0, coalesce(sum(s), 0) / least(array_length(a, 1), 3)) end
  from per_a;
$$;

-- Venues ranked for a musician. Weights live here so they're easy to tune.
-- Returns a score 0..100 plus human-readable reasons shown on each result.
create function public.match_venues(p_profile uuid, p_limit int default 50)
returns table (venue_id uuid, score int, distance_mi double precision, reasons text[])
language sql stable as $$
  with me as (
    select p.*, coalesce(array_agg(pg.genre_id) filter (where pg.genre_id is not null), '{}') as genre_ids
    from public.profiles p left join public.profile_genres pg on pg.profile_id = p.id
    where p.id = p_profile group by p.id
  ),
  v as (
    select ve.*, coalesce(array_agg(vg.genre_id) filter (where vg.genre_id is not null), '{}') as genre_ids
    from public.venues ve left join public.venue_genres vg on vg.venue_id = ve.id
    group by ve.id
  ),
  scored as (
    select v.id,
           public.genre_fit(me.genre_ids, v.genre_ids) as gfit,
           case when me.lat is null or v.lat is null then null
                else public.miles_between(me.lat, me.lng, v.lat, v.lng) end as dist,
           me.travel_radius_mi as radius,
           cardinality(array(select unnest(me.genre_ids) intersect select unnest(v.genre_ids))) as shared,
           v.has_pa, v.has_backline
    from v cross join me
  )
  select id,
         round(
           40 * gfit
           + 25 * case when dist is null then 0.5 when dist <= radius then 1 - (dist / radius) * 0.5 else 0 end
           + 15 * 0.5   -- act size vs stage: neutral until profiles record band size
           + 10 * case when has_pa then 1 else 0.5 end
           + 10 * case when has_backline then 1 else 0.5 end
         )::int as score,
         dist,
         array_remove(array[
           case when shared > 0 then shared || ' shared genre' || case when shared > 1 then 's' else '' end
                when gfit > 0 then 'Related genres' end,
           case when dist is null then null
                when dist < 1 then 'Under a mile away'
                when round(dist::numeric) = 1 then '1 mile away'
                else round(dist::numeric) || ' miles away' end,
           case when has_pa then 'Has a PA' end,
           case when has_backline then 'Backline provided' end
         ], null) as reasons
  from scored
  where dist is null or dist <= greatest(radius * 1.5, 10)
  order by score desc, dist nulls last
  limit p_limit;
$$;

-- Musician search with filters. All arguments optional.
create function public.search_musicians(
  p_instrument int default null,
  p_genres int[] default null,
  p_lat double precision default null,
  p_lng double precision default null,
  p_radius_mi int default 50,
  p_min_skill int default 1,
  p_limit int default 50
)
returns table (profile_id uuid, distance_mi double precision, genre_score double precision)
language sql stable as $$
  select p.id,
         case when p_lat is null or p.lat is null then null
              else public.miles_between(p_lat, p_lng, p.lat, p.lng) end as dist,
         case when p_genres is null then 0
              else public.genre_fit(p_genres, coalesce((select array_agg(genre_id) from public.profile_genres where profile_id = p.id), '{}')) end as gs
  from public.profiles p
  where p.display_name <> ''
    and (p_instrument is null or exists (
          select 1 from public.profile_instruments pi
          where pi.profile_id = p.id and pi.instrument_id = p_instrument and pi.skill >= p_min_skill))
    and (p_genres is null or exists (
          select 1 from public.profile_genres pg
          join public.genres g on g.id = pg.genre_id
          where pg.profile_id = p.id
            and (g.id = any(p_genres) or coalesce(g.parent_id, g.id) in (
                  select coalesce(parent_id, id) from public.genres where id = any(p_genres)))))
    and (p_lat is null or p.lat is null or public.miles_between(p_lat, p_lng, p.lat, p.lng) <= p_radius_mi)
  order by gs desc, dist nulls last, p.updated_at desc
  limit p_limit;
$$;
