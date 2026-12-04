-- Backline: real DFW venues (basic listings) replacing the fictional samples.
-- Names, addresses and genres come only from the public sources in source_url, checked 2026-12-04.
-- Capacity, pay and tech details are left blank on purpose: venues fill them in after claiming.
-- Directory entries can be out of date, so these show a "details not yet confirmed" note until claimed.

alter table public.venues add column if not exists source_url text;
alter table public.venues add column if not exists details_verified boolean not null default true;
create unique index if not exists venues_name_city_key on public.venues (lower(name), city);

-- Remove the fictional sample venues (and any test gigs or reviews attached to them)
delete from public.venues where is_sample;

-- New rows from public sources start unconfirmed
alter table public.venues alter column details_verified set default false;

with v as (
  insert into public.venues (name, venue_type, address, city, lat, lng, source_url)
  values
  ('Andy''s Bar', 'bar', '122 North Locust Street', 'Denton', 33.2148, -97.1331, 'https://gov.texas.gov/Apps/Music/Directory/results/venues/region/dfw/p1'),
  ('Angelo''s Barb-b-que', 'restaurant', '2533 White Settlement Road', 'Fort Worth', 32.7555, -97.3308, 'https://gov.texas.gov/Apps/Music/Directory/results/venues/region/dfw/p1'),
  ('Arlington Backyard', 'other', '1650 East Randol Mill Road, Suite 140', 'Arlington', 32.7357, -97.1081, 'https://gov.texas.gov/Apps/Music/Directory/results/venues/region/dfw/p1'),
  ('Arts Fifth Avenue', 'other', '1628 Fifth Avenue', 'Fort Worth', 32.7555, -97.3308, 'https://gov.texas.gov/Apps/Music/Directory/results/venues/region/dfw/p1'),
  ('Balcony Club', 'bar', '1825 Abrams', 'Dallas', 32.7767, -96.797, 'https://gov.texas.gov/Apps/Music/Directory/results/venues/region/dfw/p1'),
  ('Barley House', 'bar', '5612 Yale Blvd.', 'Dallas', 32.7767, -96.797, 'https://gov.texas.gov/Apps/Music/Directory/results/venues/region/dfw/p1'),
  ('The Kessler Theater', 'theater', '1230 West Davis Street', 'Dallas', 32.7767, -96.797, 'https://gov.texas.gov/Apps/Music/Directory/results/venues/region/dfw/p8'),
  ('Keys Lounge', 'bar', '5677-H Westcreek', 'Fort Worth', 32.7555, -97.3308, 'https://gov.texas.gov/Apps/Music/Directory/results/venues/region/dfw/p8'),
  ('Lee Harvey''s', 'bar', '1807 Gould Street', 'Dallas', 32.7767, -96.797, 'https://gov.texas.gov/Apps/Music/Directory/results/venues/region/dfw/p8'),
  ('Live at Mokah', 'club', '2803 Taylor Street', 'Dallas', 32.7767, -96.797, 'https://gov.texas.gov/Apps/Music/Directory/results/venues/region/dfw/p8'),
  ('Longhorn Saloon', 'bar', '121 West Exchange Avenue', 'Fort Worth', 32.7555, -97.3308, 'https://gov.texas.gov/Apps/Music/Directory/results/venues/region/dfw/p8'),
  ('Love & War in Texas', 'restaurant', '601 East Plano Parkway', 'Plano', 33.0198, -96.6989, 'https://gov.texas.gov/Apps/Music/Directory/results/venues/region/dfw/p8'),
  ('Magnolia Motor Lounge', 'bar', '3005 Morton Street', 'Fort Worth', 32.7555, -97.3308, 'https://gov.texas.gov/Apps/Music/Directory/results/venues/region/dfw/p8'),
  ('Mama Tried', 'bar', '215 Henry Street', 'Dallas', 32.7767, -96.797, 'https://gov.texas.gov/Apps/Music/Directory/results/venues/region/dfw/p9'),
  ('Mavericks Bar and Grill', 'bar', '601 East Main Street', 'Arlington', 32.7357, -97.1081, 'https://gov.texas.gov/Apps/Music/Directory/results/venues/region/dfw/p9'),
  ('Dan''s Silverleaf', 'bar', '', 'Denton', 33.2148, -97.1331, 'https://www.discoverdenton.com/music/live-music-venues'),
  ('Harvest House', 'bar', '', 'Denton', 33.2148, -97.1331, 'https://www.discoverdenton.com/music/live-music-venues'),
  ('Rubber Gloves Rehearsal Studios', 'club', '', 'Denton', 33.2148, -97.1331, 'https://www.discoverdenton.com/music/live-music-venues'),
  ('The Pony', 'bar', '', 'Denton', 33.2148, -97.1331, 'https://www.discoverdenton.com/music/live-music-venues'),
  ('Shuck Me', 'restaurant', '', 'Denton', 33.2148, -97.1331, 'https://www.discoverdenton.com/music/live-music-venues'),
  ('Graffiti Pasta', 'restaurant', '', 'Denton', 33.2148, -97.1331, 'https://www.discoverdenton.com/music/live-music-venues'),
  ('Flying Saucer Draught Emporium', 'bar', '', 'Fort Worth', 32.7555, -97.3308, 'https://www.fortworth.com/blog/stories/post/nightlife-venues-in-fort-worth-texas/'),
  ('Scat Jazz Lounge', 'bar', '', 'Fort Worth', 32.7555, -97.3308, 'https://www.fortworth.com/blog/stories/post/nightlife-venues-in-fort-worth-texas/'),
  ('Billy Bob''s Texas', 'club', '', 'Fort Worth', 32.7555, -97.3308, 'https://www.fortworth.com/blog/stories/post/nightlife-venues-in-fort-worth-texas/'),
  ('Lola''s Saloon & Trailer Park', 'bar', '', 'Fort Worth', 32.7555, -97.3308, 'https://www.fortworth.com/blog/stories/post/nightlife-venues-in-fort-worth-texas/'),
  ('Main at South Side (MASS)', 'club', '', 'Fort Worth', 32.7555, -97.3308, 'https://www.fortworth.com/blog/stories/post/nightlife-venues-in-fort-worth-texas/'),
  ('Tulips FTW', 'club', '', 'Fort Worth', 32.7555, -97.3308, 'https://www.fortworth.com/blog/stories/post/nightlife-venues-in-fort-worth-texas/'),
  ('The Boiled Owl Tavern', 'bar', '', 'Fort Worth', 32.7555, -97.3308, 'https://www.fortworth.com/blog/stories/post/nightlife-venues-in-fort-worth-texas/'),
  ('Ridglea Theater', 'theater', '', 'Fort Worth', 32.7555, -97.3308, 'https://www.fortworth.com/blog/stories/post/nightlife-venues-in-fort-worth-texas/'),
  ('The Post at River East', 'bar', '', 'Fort Worth', 32.7555, -97.3308, 'https://www.fortworth.com/blog/stories/post/nightlife-venues-in-fort-worth-texas/')
  on conflict do nothing
  returning id, name, city
)
insert into public.venue_genres (venue_id, genre_id)
select v.id, g.id
from v
join (values
  ('Angelo''s Barb-b-que', 'Fort Worth', 'Country'),
  ('Arts Fifth Avenue', 'Fort Worth', 'Jazz'),
  ('Balcony Club', 'Dallas', 'Blues'),
  ('Balcony Club', 'Dallas', 'Jazz'),
  ('Barley House', 'Dallas', 'Country'),
  ('Barley House', 'Dallas', 'Rock'),
  ('The Kessler Theater', 'Dallas', 'Folk'),
  ('The Kessler Theater', 'Dallas', 'Jazz'),
  ('Keys Lounge', 'Fort Worth', 'Blues'),
  ('Keys Lounge', 'Fort Worth', 'Rock'),
  ('Lee Harvey''s', 'Dallas', 'Country'),
  ('Lee Harvey''s', 'Dallas', 'Rock'),
  ('Live at Mokah', 'Dallas', 'Rock'),
  ('Longhorn Saloon', 'Fort Worth', 'Country'),
  ('Love & War in Texas', 'Plano', 'Americana'),
  ('Love & War in Texas', 'Plano', 'Country'),
  ('Love & War in Texas', 'Plano', 'Rock'),
  ('Magnolia Motor Lounge', 'Fort Worth', 'Americana'),
  ('Magnolia Motor Lounge', 'Fort Worth', 'Blues'),
  ('Magnolia Motor Lounge', 'Fort Worth', 'Rock'),
  ('Mama Tried', 'Dallas', 'Americana'),
  ('Mama Tried', 'Dallas', 'Country'),
  ('Dan''s Silverleaf', 'Denton', 'Rock'),
  ('Dan''s Silverleaf', 'Denton', 'Jazz'),
  ('Dan''s Silverleaf', 'Denton', 'Blues'),
  ('Dan''s Silverleaf', 'Denton', 'Country'),
  ('Scat Jazz Lounge', 'Fort Worth', 'Jazz'),
  ('Billy Bob''s Texas', 'Fort Worth', 'Country'),
  ('Main at South Side (MASS)', 'Fort Worth', 'Rock'),
  ('Main at South Side (MASS)', 'Fort Worth', 'Country'),
  ('Main at South Side (MASS)', 'Fort Worth', 'Folk'),
  ('Tulips FTW', 'Fort Worth', 'Folk'),
  ('Tulips FTW', 'Fort Worth', 'Hip-Hop'),
  ('Tulips FTW', 'Fort Worth', 'Rock'),
  ('The Post at River East', 'Fort Worth', 'Singer-Songwriter')
) as m(name, city, genre) on m.name = v.name and m.city = v.city
join public.genres g on g.name = m.genre;

alter table public.venues alter column details_verified set default true;

-- Once an owner's claim is approved, the listing counts as confirmed
create or replace function public.approve_claim(p_claim bigint) returns void
language plpgsql security definer set search_path = public as $$
declare c public.venue_claims;
begin
  select * into c from public.venue_claims where id = p_claim;
  if not found then raise exception 'No claim %', p_claim; end if;
  update public.venues set claimed_by = c.user_id, details_verified = true where id = c.venue_id;
  update public.venue_claims set status = 'approved' where id = p_claim;
  update public.venue_claims set status = 'rejected'
    where venue_id = c.venue_id and id <> p_claim and status = 'pending';
end;
$$;
revoke execute on function public.approve_claim(bigint) from public, anon, authenticated;
