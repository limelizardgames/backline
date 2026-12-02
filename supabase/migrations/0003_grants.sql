-- Backline: explicit API permissions.
-- Newer Supabase projects don't always expose tables created in SQL to the API roles.
-- Safe to run more than once. Row-level security still decides which rows each person can see or change.

grant usage on schema public to anon, authenticated;

grant select on public.genres, public.instruments, public.profiles, public.profile_genres,
  public.profile_instruments, public.venues, public.venue_genres to anon, authenticated;

grant insert, update, delete on public.profiles, public.profile_genres, public.profile_instruments,
  public.blocks, public.messages to authenticated;
grant select on public.blocks, public.messages to authenticated;
grant update on public.venues to authenticated;
grant insert on public.reports to authenticated;

grant usage, select on all sequences in schema public to authenticated;

grant execute on function public.miles_between(double precision, double precision, double precision, double precision),
  public.genre_fit(int[], int[]),
  public.match_venues(uuid, int),
  public.search_musicians(int, int[], double precision, double precision, int, int, int)
  to anon, authenticated;
