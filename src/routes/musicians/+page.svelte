<script>
	import { friendlyError } from '#lib/errors.js';
	import { supabase, configured } from '#lib/supabase.js';
	import { loadLookups, SKILL_LABELS } from '#lib/lookups.js';
	import { CITIES, cityCoords } from '#lib/places.js';
	import GenrePicker from '#lib/components/GenrePicker.svelte';
	import MusicianCard from '#lib/components/MusicianCard.svelte';
	import AdSlot from '#lib/components/AdSlot.svelte';

	/** @type {import('#lib/lookups.js').Genre[]} */
	let genres = $state([]);
	/** @type {import('#lib/lookups.js').Instrument[]} */
	let instruments = $state([]);

	let instrument = $state('');
	let genreIds = $state(/** @type {number[]} */ ([]));
	let city = $state('');
	let radius = $state(30);
	let minSkill = $state(1);
	let showGenres = $state(false);

	/** @type {{ p: any, distance: number | null }[]} */
	let results = $state([]);
	let loading = $state(true);
	let error = $state('');

	const instrumentName = $derived(new Map(instruments.map((i) => [i.id, i.name])));
	const genreName = $derived(new Map(genres.map((g) => [g.id, g.name])));

	if (configured)
		loadLookups()
			.then((lk) => {
				genres = lk.genres;
				instruments = lk.instruments;
				search();
			})
			.catch((e) => {
				error = friendlyError(e);
				loading = false;
			});

	async function search() {
		loading = true;
		error = '';
		const c = cityCoords(city);
		const { data: hits, error: err } = await supabase.rpc('search_musicians', {
			p_instrument: instrument ? Number(instrument) : null,
			p_genres: genreIds.length ? genreIds : null,
			p_lat: c?.lat ?? null,
			p_lng: c?.lng ?? null,
			p_radius_mi: radius,
			p_min_skill: minSkill
		});
		if (err) {
			error = friendlyError(err);
			loading = false;
			return;
		}
		const ids = hits.map((/** @type {any} */ h) => h.profile_id);
		if (!ids.length) {
			results = [];
			loading = false;
			return;
		}
		const { data: profiles, error: err2 } = await supabase
			.from('profiles')
			.select('id, display_name, city, looking_for, profile_genres(genre_id), profile_instruments(instrument_id, skill)')
			.in('id', ids);
		if (err2) error = friendlyError(err2);
		const byId = new Map((profiles ?? []).map((p) => [p.id, p]));
		results = hits
			.filter((/** @type {any} */ h) => byId.has(h.profile_id))
			.map((/** @type {any} */ h) => ({ p: byId.get(h.profile_id), distance: h.distance_mi }));
		loading = false;
	}

	/** @param {SubmitEvent} e */
	function submit(e) {
		e.preventDefault();
		search();
	}
</script>

<svelte:head><title>Find musicians · Backline</title></svelte:head>

<h1>Find musicians</h1>

<form class="card filters" onsubmit={submit}>
	<div class="row">
		<div class="field">
			<label for="inst">Plays</label>
			<select id="inst" bind:value={instrument}>
				<option value="">Any instrument</option>
				{#each instruments as i (i.id)}<option value={String(i.id)}>{i.name}</option>{/each}
			</select>
		</div>
		<div class="field">
			<label for="skill">Skill at least</label>
			<select id="skill" bind:value={minSkill}>
				{#each [1, 2, 3, 4, 5] as s (s)}<option value={s}>{s} · {SKILL_LABELS[s]}</option>{/each}
			</select>
		</div>
		<div class="field">
			<label for="city">Near</label>
			<select id="city" bind:value={city}>
				<option value="">Anywhere</option>
				{#each CITIES as c (c.name)}<option>{c.name}</option>{/each}
			</select>
		</div>
		<div class="field">
			<label for="radius">Within (miles)</label>
			<input id="radius" type="number" min="1" max="500" bind:value={radius} disabled={!city} />
		</div>
	</div>
	<button type="button" class="linkbtn" aria-expanded={showGenres} onclick={() => (showGenres = !showGenres)}>
		Genres{genreIds.length ? ` (${genreIds.length})` : ''} {showGenres ? '▴' : '▾'}
	</button>
	{#if showGenres}
		<div class="field"><GenrePicker {genres} bind:selected={genreIds} max={5} /></div>
	{/if}
	<button class="btn primary">Search</button>
</form>

{#if error}<p class="error" role="alert">{error}</p>{/if}

{#if loading}
	<p class="muted">Searching…</p>
{:else if !results.length}
	<p class="muted">No musicians match yet. Try widening the distance or removing a filter.</p>
{:else}
	<p class="muted small" role="status">{results.length} musician{results.length === 1 ? '' : 's'}</p>
	<div class="grid">
		{#each results as r (r.p.id)}
			<MusicianCard p={r.p} {instrumentName} {genreName} distance={r.distance} />
		{/each}
	</div>
{/if}

<AdSlot placement="musicians-bottom" />

<style>
	.filters {
		margin-bottom: 20px;
	}
	.row {
		display: grid;
		gap: 0 12px;
		grid-template-columns: repeat(auto-fit, minmax(170px, 1fr));
	}
	.linkbtn {
		background: none;
		border: 0;
		padding: 0;
		min-height: 44px;
		color: var(--accent-strong);
		font: inherit;
		font-weight: 600;
		cursor: pointer;
		display: block;
		margin-bottom: 8px;
	}
</style>
