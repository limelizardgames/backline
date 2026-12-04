-- Backline Phase 2: venue claims, gig posts and applications, venue reviews, featured listings.
-- Run in the Supabase SQL editor after 0001-0003. Safe to run once.

-- ---------------------------------------------------------------------------
-- Featured venues (set by an admin for now; paid boosts come later)
-- ---------------------------------------------------------------------------

alter table public.venues add column featured_until timestamptz;

-- ---------------------------------------------------------------------------
-- Venue claims: an owner or booker asks to manage a listing; an admin approves
-- ---------------------------------------------------------------------------

create table public.venue_claims (
  id bigint generated always as identity primary key,
  venue_id uuid not null references public.venues (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  contact_name text not null check (char_length(contact_name) between 1 and 100),
  role text not null check (char_length(role) between 1 and 60),       -- e.g. owner, talent buyer
  phone text not null default '' check (char_length(phone) <= 30),
  message text not null default '' check (char_length(message) <= 1000),
  status text not null default 'pending' check (status in ('pending', 'approved', 'rejected')),
  created_at timestamptz not null default now(),
  unique (venue_id, user_id)
);

alter table public.venue_claims enable row level security;
create policy "request a claim" on public.venue_claims for insert
  with check (auth.uid() = user_id and status = 'pending');
create policy "see own claims" on public.venue_claims for select using (auth.uid() = user_id);

-- Admin-only: approve a claim. Run in the SQL editor: select public.approve_claim(<claim id>);
create function public.approve_claim(p_claim bigint) returns void
language plpgsql security definer set search_path = public as $$
declare c public.venue_claims;
begin
  select * into c from public.venue_claims where id = p_claim;
  if not found then raise exception 'No claim %', p_claim; end if;
  update public.venues set claimed_by = c.user_id where id = c.venue_id;
  update public.venue_claims set status = 'approved' where id = p_claim;
  update public.venue_claims set status = 'rejected'
    where venue_id = c.venue_id and id <> p_claim and status = 'pending';
end;
$$;
revoke execute on function public.approve_claim(bigint) from public, anon, authenticated;

-- Venue owners manage their venue's genres
create policy "owner adds venue genres" on public.venue_genres for insert
  with check (exists (select 1 from public.venues v where v.id = venue_id and v.claimed_by = auth.uid()));
create policy "owner removes venue genres" on public.venue_genres for delete
  using (exists (select 1 from public.venues v where v.id = venue_id and v.claimed_by = auth.uid()));

-- Owners must not be able to feature their own venue for free
create function public.guard_venue_owner_update() returns trigger
language plpgsql as $$
begin
  if current_user in ('anon', 'authenticated') then
    new.featured_until := old.featured_until;
    new.claimed_by := old.claimed_by;
    new.is_sample := old.is_sample;
  end if;
  return new;
end;
$$;
create trigger venues_owner_guard before update on public.venues
  for each row execute function public.guard_venue_owner_update();

-- ---------------------------------------------------------------------------
-- Gig posts and one-tap applications
-- ---------------------------------------------------------------------------

create table public.gigs (
  id uuid primary key default gen_random_uuid(),
  venue_id uuid not null references public.venues (id) on delete cascade,
  posted_by uuid not null references auth.users (id) on delete cascade,
  title text not null check (char_length(title) between 3 and 120),
  gig_date date not null,
  start_time text not null default '' check (char_length(start_time) <= 20),
  set_length_min int check (set_length_min between 10 and 300),
  pay_notes text not null default '' check (char_length(pay_notes) <= 200),
  description text not null default '' check (char_length(description) <= 2000),
  status text not null default 'open' check (status in ('open', 'filled', 'cancelled')),
  boosted_until timestamptz,
  created_at timestamptz not null default now()
);
create index gigs_open_idx on public.gigs (gig_date) where status = 'open';

create table public.gig_genres (
  gig_id uuid references public.gigs (id) on delete cascade,
  genre_id int references public.genres (id) on delete cascade,
  primary key (gig_id, genre_id)
);

create table public.gig_applications (
  id bigint generated always as identity primary key,
  gig_id uuid not null references public.gigs (id) on delete cascade,
  applicant_id uuid not null references auth.users (id) on delete cascade,
  note text not null default '' check (char_length(note) <= 500),
  status text not null default 'pending' check (status in ('pending', 'accepted', 'declined')),
  created_at timestamptz not null default now(),
  unique (gig_id, applicant_id)
);

alter table public.gigs enable row level security;
alter table public.gig_genres enable row level security;
alter table public.gig_applications enable row level security;

-- Is the signed-in user the owner of this gig's venue?
create function public.owns_gig(p_gig uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.gigs g join public.venues v on v.id = g.venue_id
    where g.id = p_gig and v.claimed_by = auth.uid()
  );
$$;

create policy "gigs are public" on public.gigs for select using (true);
create policy "owners post gigs" on public.gigs for insert
  with check (
    auth.uid() = posted_by
    and exists (select 1 from public.venues v where v.id = venue_id and v.claimed_by = auth.uid())
  );
create policy "owners edit gigs" on public.gigs for update
  using (exists (select 1 from public.venues v where v.id = venue_id and v.claimed_by = auth.uid()))
  with check (exists (select 1 from public.venues v where v.id = venue_id and v.claimed_by = auth.uid()));
create policy "owners delete gigs" on public.gigs for delete
  using (exists (select 1 from public.venues v where v.id = venue_id and v.claimed_by = auth.uid()));

create function public.guard_gig_boost() returns trigger
language plpgsql as $$
begin
  if current_user in ('anon', 'authenticated') then
    if tg_op = 'INSERT' then new.boosted_until := null;
    else new.boosted_until := old.boosted_until; end if;
  end if;
  return new;
end;
$$;
create trigger gigs_boost_guard before insert or update on public.gigs
  for each row execute function public.guard_gig_boost();

create policy "gig genres are public" on public.gig_genres for select using (true);
create policy "owners add gig genres" on public.gig_genres for insert with check (public.owns_gig(gig_id));
create policy "owners remove gig genres" on public.gig_genres for delete using (public.owns_gig(gig_id));

create policy "apply to open gigs" on public.gig_applications for insert
  with check (
    auth.uid() = applicant_id
    and status = 'pending'
    and exists (select 1 from public.gigs g where g.id = gig_id and g.status = 'open' and g.gig_date >= current_date)
    and not public.owns_gig(gig_id)
  );
create policy "see own applications" on public.gig_applications for select
  using (auth.uid() = applicant_id or public.owns_gig(gig_id));
create policy "withdraw own application" on public.gig_applications for delete using (auth.uid() = applicant_id);
create policy "owners answer applications" on public.gig_applications for update
  using (public.owns_gig(gig_id)) with check (public.owns_gig(gig_id));

-- Owners may only change an application's status, not its note or applicant
create function public.guard_application_update() returns trigger
language plpgsql as $$
begin
  new.gig_id := old.gig_id;
  new.applicant_id := old.applicant_id;
  new.note := old.note;
  return new;
end;
$$;
create trigger gig_applications_guard before update on public.gig_applications
  for each row execute function public.guard_application_update();

-- ---------------------------------------------------------------------------
-- Musician reviews of venues (how the venue treats performers)
-- ---------------------------------------------------------------------------

create table public.venue_reviews (
  venue_id uuid references public.venues (id) on delete cascade,
  reviewer_id uuid references auth.users (id) on delete cascade,
  overall smallint not null check (overall between 1 and 5),
  paid_on_time smallint check (paid_on_time between 1 and 5),
  sound smallint check (sound between 1 and 5),
  crowd smallint check (crowd between 1 and 5),
  comment text not null default '' check (char_length(comment) <= 1500),
  played_on date,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (venue_id, reviewer_id)
);

alter table public.venue_reviews enable row level security;
create policy "reviews are public" on public.venue_reviews for select using (true);
create policy "write own review" on public.venue_reviews for insert
  with check (
    auth.uid() = reviewer_id
    and not exists (select 1 from public.venues v where v.id = venue_id and v.claimed_by = auth.uid())
  );
create policy "edit own review" on public.venue_reviews for update
  using (auth.uid() = reviewer_id) with check (auth.uid() = reviewer_id);
create policy "delete own review" on public.venue_reviews for delete using (auth.uid() = reviewer_id);

create trigger venue_reviews_touch before update on public.venue_reviews
  for each row execute function public.touch_updated_at();

create view public.venue_ratings with (security_invoker = true) as
  select venue_id,
         count(*)::int as review_count,
         round(avg(overall), 1) as overall,
         round(avg(paid_on_time), 1) as paid_on_time,
         round(avg(sound), 1) as sound,
         round(avg(crowd), 1) as crowd
  from public.venue_reviews group by venue_id;

-- ---------------------------------------------------------------------------
-- API permissions (row-level security above still decides which rows)
-- ---------------------------------------------------------------------------

grant select on public.gigs, public.gig_genres, public.venue_reviews, public.venue_ratings to anon, authenticated;
grant insert, update, delete on public.gigs, public.gig_genres, public.gig_applications, public.venue_reviews to authenticated;
grant select on public.gig_applications, public.venue_claims to authenticated;
grant insert on public.venue_claims to authenticated;
grant insert, delete on public.venue_genres to authenticated;
grant usage, select on all sequences in schema public to authenticated;
grant execute on function public.owns_gig(uuid) to anon, authenticated;
