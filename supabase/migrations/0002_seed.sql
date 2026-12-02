-- Backline: lookup data and SAMPLE venues for development.
-- The venues below are made up (is_sample = true) so we can test matching in DFW.
-- Replace them with real, verified DFW listings before launch:
--   delete from public.venues where is_sample;

-- Parent genres first, then sub-genres
insert into public.genres (name) values
  ('Rock'), ('Metal'), ('Punk'), ('Indie'), ('Pop'), ('Country'), ('Folk'),
  ('Blues'), ('Jazz'), ('R&B / Soul'), ('Hip-Hop'), ('Electronic'), ('Latin'),
  ('Gospel / Worship'), ('Classical'), ('Reggae'), ('Funk');

insert into public.genres (name, parent_id)
select v.name, g.id from (values
  ('Classic Rock', 'Rock'), ('Alternative', 'Rock'), ('Hard Rock', 'Rock'), ('Southern Rock', 'Rock'), ('Psych Rock', 'Rock'),
  ('Thrash', 'Metal'), ('Doom', 'Metal'), ('Death Metal', 'Metal'), ('Metalcore', 'Metal'), ('Prog Metal', 'Metal'),
  ('Pop Punk', 'Punk'), ('Hardcore', 'Punk'), ('Emo', 'Punk'),
  ('Indie Rock', 'Indie'), ('Indie Folk', 'Indie'), ('Shoegaze', 'Indie'),
  ('Red Dirt', 'Country'), ('Americana', 'Country'), ('Honky Tonk', 'Country'), ('Texas Country', 'Country'),
  ('Bluegrass', 'Folk'), ('Singer-Songwriter', 'Folk'),
  ('Texas Blues', 'Blues'), ('Blues Rock', 'Blues'),
  ('Bebop', 'Jazz'), ('Jazz Fusion', 'Jazz'), ('Big Band', 'Jazz'),
  ('Neo-Soul', 'R&B / Soul'), ('Motown', 'R&B / Soul'),
  ('House', 'Electronic'), ('Techno', 'Electronic'), ('Synthwave', 'Electronic'),
  ('Tejano', 'Latin'), ('Cumbia', 'Latin'), ('Mariachi', 'Latin')
) as v(name, parent) join public.genres g on g.name = v.parent;

insert into public.instruments (name) values
  ('Vocals'), ('Lead Guitar'), ('Rhythm Guitar'), ('Acoustic Guitar'), ('Bass'), ('Drums'),
  ('Percussion'), ('Keys / Piano'), ('Synth'), ('Saxophone'), ('Trumpet'), ('Trombone'),
  ('Violin / Fiddle'), ('Cello'), ('Pedal Steel'), ('Banjo'), ('Mandolin'), ('Harmonica'),
  ('DJ'), ('Producer'), ('Upright Bass'), ('Accordion');

-- SAMPLE venues (fictional). Coordinates are city centers.
with v as (
  insert into public.venues
    (name, venue_type, city, lat, lng, capacity, all_ages, pay_model, has_pa, has_backline, has_sound_engineer, stage_notes, booking_info, is_sample)
  values
    ('Sample: The Rusty Amp',        'club',        'Dallas',     32.7843, -96.7837, 300, false, 'door split', true,  true,  true,  'Large stage, full drum kit and two bass amps.', 'Email a link to your music and three open dates. Books 6 weeks out.', true),
    ('Sample: Cowtown Social Hall',  'bar',         'Fort Worth', 32.7555, -97.3308, 180, false, 'guarantee',  true,  false, true,  'Corner stage, bring your own amps.',             'Pitch through the website form.', true),
    ('Sample: Square Note Cafe',     'coffee shop', 'Denton',     33.2148, -97.1331,  60, true,  'tips',       true,  false, false, 'Small PA with 2 mics. Acoustic sets only.',     'Sign-up sheet for Thursday open mic.', true),
    ('Sample: Basement Signal',      'club',        'Denton',     33.2160, -97.1290, 150, true,  'door split', true,  true,  true,  'Low stage, loud room.',                          'DM booking on socials.', true),
    ('Sample: Blue Lantern Lounge',  'bar',         'Dallas',     32.8010, -96.7990,  90, false, 'guarantee',  true,  false, true,  'Piano on stage.',                                'Books jazz and blues trios, weeknights.', true),
    ('Sample: Iron Gate Brewing',    'brewery',     'Plano',      33.0198, -96.6989, 250, true,  'guarantee',  false, false, false, 'Outdoor patio stage, bring a full PA.',          'Weekend afternoon slots, family crowd.', true),
    ('Sample: Arlington Music Barn', 'theater',     'Arlington',  32.7357, -97.1081, 600, true,  'varies',     true,  true,  true,  'Theater stage, house lights, green room.',       'Booking agent contact on website.', true),
    ('Sample: The Rail Yard',        'bar',         'Fort Worth', 32.7400, -97.3200, 220, false, 'door split', true,  false, true,  'Wide stage, house drum kit on request.',        'Text the booker with your EPK.', true)
  returning id, name
)
insert into public.venue_genres (venue_id, genre_id)
select v.id, g.id
from v join (values
  ('Sample: The Rusty Amp', 'Metal'), ('Sample: The Rusty Amp', 'Hard Rock'), ('Sample: The Rusty Amp', 'Punk'), ('Sample: The Rusty Amp', 'Thrash'),
  ('Sample: Cowtown Social Hall', 'Texas Country'), ('Sample: Cowtown Social Hall', 'Red Dirt'), ('Sample: Cowtown Social Hall', 'Honky Tonk'), ('Sample: Cowtown Social Hall', 'Americana'),
  ('Sample: Square Note Cafe', 'Singer-Songwriter'), ('Sample: Square Note Cafe', 'Indie Folk'), ('Sample: Square Note Cafe', 'Folk'),
  ('Sample: Basement Signal', 'Indie Rock'), ('Sample: Basement Signal', 'Punk'), ('Sample: Basement Signal', 'Emo'), ('Sample: Basement Signal', 'Shoegaze'),
  ('Sample: Blue Lantern Lounge', 'Jazz'), ('Sample: Blue Lantern Lounge', 'Texas Blues'), ('Sample: Blue Lantern Lounge', 'Neo-Soul'),
  ('Sample: Iron Gate Brewing', 'Classic Rock'), ('Sample: Iron Gate Brewing', 'Americana'), ('Sample: Iron Gate Brewing', 'Funk'),
  ('Sample: Arlington Music Barn', 'Rock'), ('Sample: Arlington Music Barn', 'Country'), ('Sample: Arlington Music Barn', 'Tejano'), ('Sample: Arlington Music Barn', 'Pop'),
  ('Sample: The Rail Yard', 'Southern Rock'), ('Sample: The Rail Yard', 'Blues Rock'), ('Sample: The Rail Yard', 'Red Dirt')
) as m(venue, genre) on m.venue = v.name
join public.genres g on g.name = m.genre;
