<script>
	import { friendlyError } from '#lib/errors.js';
	import { resolve } from '$app/paths';
	import { supabase, configured } from '#lib/supabase.js';
	import { auth } from '#lib/auth.svelte.js';
	import { loadLookups } from '#lib/lookups.js';
	import { CITIES } from '#lib/places.js';
	import AdSlot from '#lib/components/AdSlot.svelte';
	import Stars from '#lib/components/Stars.svelte';
	import { isFeatured } from '#lib/gigs.js';

	/** @type {any[]} */
	let venues = $state([]);
	/** @type {Map<string, { score: number, reasons: string[], distance_mi: number | null }>} */
	let matches = $state(new Map());
	let genreName = $state(new Map());
	/** @type {Map<string, any>} */
	let ratings = $state(new Map());
	/** @type {import('#lib/lookups.js').Genre[]} */
	let genres = $state([]);
	let loading = $state(true);
	let error = $state('');

	let mode = $state(/** @type {'match' | 'all'} */ ('all'));
	let city = $state('');
	let genre = $state('');
	let allAges = $state(false);
	let needsPa = $state(false);

	$effect(() => {
		if (!configured || !auth.ready) return;
		load(auth.user?.id ?? null);
	});

	/** @param {string | null} uid */
	async function load(uid) {
		error = '';
		try {
			await loadData(uid);
		} catch (e) {
			error = friendlyError(e);
		} finally {
			loading = false;
		}
	}

	/** @param {string | null} uid */
	async function loadData(uid) {
		loading = true;
		const [lk, res, rt] = await Promise.all([
			loadLookups(),
			supabase.from('venues').select('*, venue_genres(genre_id)').order('name'),
			supabase.from('venue_ratings').select('venue_id, overall, review_count')
		]);
		genres = lk.genres;
		genreName = new Map(lk.genres.map((g) => [g.id, g.name]));
		if (res.error) error = friendlyError(res.error);
		venues = res.data ?? [];
		ratings = new Map((rt.data ?? []).map((r) => [r.venue_id, r]));
		if (uid) {
			const m = await supabase.rpc('match_venues', { p_profile: uid });
			if (m.error) error = friendlyError(m.error);
			else {
				matches = new Map(m.data.map((/** @type {any} */ r) => [r.venue_id, r]));
				if (matches.size) mode = 'match';
			}
		}
		loading = false;
	}

	/** @param {any} v */
	function genreFamily(v) {
		const ids = new Set(v.venue_genres.map((/** @type {any} */ g) => g.genre_id));
		for (const g of genres) if (ids.has(g.id) && g.parent_id) ids.add(g.parent_id);
		return ids;
	}

	const shown = $derived.by(() => {
		let list = venues.filter(
			(v) =>
				(!city || v.city === city) &&
				(!genre || genreFamily(v).has(Number(genre))) &&
				(!allAges || v.all_ages) &&
				(!needsPa || v.has_pa)
		);
		if (mode === 'match') {
			list = list.filter((v) => matches.has(v.id));
			list.sort((a, b) => (matches.get(b.id)?.score ?? 0) - (matches.get(a.id)?.score ?? 0));
		}
		if (mode === 'all') list = [...list.filter(isFeatured), ...list.filter((v) => !isFeatured(v))];
		return list;
	});
</script>

<svelte:head><title>Venues · Backline</title></svelte:head>

<h1>Venues</h1>

{#if auth.user && matches.size}
	<div class="tabs" role="tablist">
		<button role="tab" aria-selected={mode === 'match'} onclick={() => (mode = 'match')}>Best fit for me</button>
		<button role="tab" aria-selected={mode === 'all'} onclick={() => (mode = 'all')}>All venues</button>
	</div>
{:else if auth.ready && !auth.user}
	<p class="notice">
		<a href={resolve('/login')}>Sign in</a> and add your genres to see which venues fit your music best.
	</p>
{/if}

<div class="card filters">
	<div class="field">
		<label for="city">City</label>
		<select id="city" bind:value={city}>
			<option value="">All DFW</option>
			{#each CITIES as c (c.name)}<option>{c.name}</option>{/each}
		</select>
	</div>
	<div class="field">
		<label for="genre">Genre</label>
		<select id="genre" bind:value={genre}>
			<option value="">Any genre</option>
			{#each genres.filter((g) => g.parent_id === null) as g (g.id)}<option value={String(g.id)}>{g.name}</option>{/each}
		</select>
	</div>
	<label class="check"><input type="checkbox" bind:checked={allAges} /> All ages</label>
	<label class="check"><input type="checkbox" bind:checked={needsPa} /> Has a PA</label>
</div>

{#if error}<p class="error" role="alert">{error}</p>{/if}

{#if loading}
	<p class="muted">Loading venues…</p>
{:else if !shown.length}
	<p class="muted">No venues match those filters.</p>
{:else}
	<div class="grid">
		{#each shown as v (v.id)}
			{@const m = matches.get(v.id)}
			<a class="card vcard" href={resolve(`venue/?id=${v.id}`)}>
				<div class="top">
					<h2>{v.name}</h2>
					{#if isFeatured(v) && mode === 'all'}<span class="feat">Featured</span>{/if}
					{#if mode === 'match' && m}<span class="score" title="Fit score">{m.score}</span>{/if}
				</div>
				<p class="muted small">
					<span class="cap">{v.venue_type}</span> · {v.city}{#if v.capacity}&nbsp;· {v.capacity} cap{/if}{#if v.all_ages}&nbsp;· all ages{/if}
				</p>
				{#if mode === 'match' && m?.reasons.length}
					<p class="why small">{m.reasons.join(' · ')}</p>
				{/if}
				<ul class="chips">
					{#each v.venue_genres.slice(0, 5) as g (g.genre_id)}<li class="chip">{genreName.get(g.genre_id)}</li>{/each}
				</ul>
				{#if ratings.get(v.id)}
					<p class="small"><Stars value={ratings.get(v.id).overall} /> <span class="muted">({ratings.get(v.id).review_count})</span></p>
				{/if}
				{#if v.is_sample}<span class="sample small">Sample listing</span>
				{:else if !v.details_verified}<span class="sample small">Details not yet confirmed by the venue</span>{/if}
			</a>
		{/each}
	</div>
{/if}

<AdSlot placement="venues-bottom" />

<style>
	.tabs {
		display: inline-flex;
		background: var(--surface-2);
		border-radius: 999px;
		padding: 4px;
		margin-bottom: 16px;
	}
	.tabs button {
		min-height: 40px;
		padding: 0 16px;
		border: 0;
		border-radius: 999px;
		background: none;
		color: var(--text);
		font: inherit;
		font-weight: 600;
		cursor: pointer;
	}
	.tabs button[aria-selected='true'] {
		background: var(--surface);
		box-shadow: var(--shadow);
	}
	.filters {
		display: grid;
		gap: 0 12px;
		grid-template-columns: repeat(auto-fit, minmax(170px, 1fr));
		align-items: end;
		margin-bottom: 20px;
	}
	.check {
		display: flex;
		align-items: center;
		gap: 8px;
		min-height: 44px;
		margin-bottom: 16px;
		font-weight: 400;
	}
	.check input {
		width: 20px;
		min-height: 20px;
	}
	.vcard {
		display: grid;
		gap: 6px;
		align-content: start;
		color: inherit;
		text-decoration: none;
	}
	.vcard:hover {
		border-color: var(--accent);
	}
	.vcard p {
		margin: 0;
	}
	.cap {
		text-transform: capitalize;
	}
	.top {
		display: flex;
		justify-content: space-between;
		gap: 8px;
		align-items: start;
	}
	h2 {
		font-size: 1.1rem;
		margin: 0;
	}
	.score {
		flex: none;
		min-width: 44px;
		padding: 4px 8px;
		border-radius: 999px;
		background: var(--accent);
		color: var(--on-accent);
		font-weight: 800;
		text-align: center;
	}
	.vcard .why {
		color: var(--text);
	}
	.feat {
		flex: none;
		padding: 2px 8px;
		border-radius: 999px;
		background: var(--accent-soft);
		font-size: 0.75rem;
		font-weight: 700;
	}
	.sample {
		color: var(--muted);
		font-style: italic;
	}
</style>
