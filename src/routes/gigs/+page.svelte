<script>
	import { supabase, configured } from '#lib/supabase.js';
	import { auth } from '#lib/auth.svelte.js';
	import { loadLookups } from '#lib/lookups.js';
	import { friendlyError, withTimeout } from '#lib/errors.js';
	import { CITIES } from '#lib/places.js';
	import { GIG_SELECT, today, isBoosted, myApplications } from '#lib/gigs.js';
	import GigCard from '#lib/components/GigCard.svelte';
	import AdSlot from '#lib/components/AdSlot.svelte';

	/** @type {any[]} */
	let gigs = $state([]);
	/** @type {any[]} */
	let pastApplied = $state([]);
	/** @type {import('#lib/lookups.js').Genre[]} */
	let genres = $state([]);
	let genreName = $state(new Map());
	/** @type {Map<string, any>} */
	let applied = $state(new Map());
	/** @type {Set<string>} */
	let ownedVenues = $state(new Set());
	let loading = $state(true);
	let error = $state('');

	let tab = $state(/** @type {'open' | 'mine'} */ ('open'));
	let city = $state('');
	let genre = $state('');

	$effect(() => {
		if (!configured || !auth.ready) return;
		load(auth.user?.id ?? null);
	});

	/** @param {string | null} uid */
	async function load(uid) {
		error = '';
		try {
			const [lk, res] = await Promise.all([
				loadLookups(),
				withTimeout(
					supabase
						.from('gigs')
						.select(GIG_SELECT)
						.eq('status', 'open')
						.gte('gig_date', today())
						.order('gig_date')
						.limit(200)
				)
			]);
			genres = lk.genres;
			genreName = new Map(lk.genres.map((g) => [g.id, g.name]));
			if (res.error) throw res.error;
			gigs = res.data ?? [];
			if (uid) {
				applied = await myApplications(uid);
				const own = await supabase.from('venues').select('id').eq('claimed_by', uid);
				ownedVenues = new Set((own.data ?? []).map((v) => v.id));
				// Gigs you applied to that are no longer open still belong in "My applications"
				const missing = [...applied.keys()].filter((id) => !gigs.some((g) => g.id === id));
				if (missing.length) {
					const r = await supabase.from('gigs').select(GIG_SELECT).in('id', missing);
					pastApplied = r.data ?? [];
				}
			}
		} catch (e) {
			error = friendlyError(e);
		} finally {
			loading = false;
		}
	}

	/** @param {any} g */
	function genreFamily(g) {
		const ids = new Set(g.gig_genres.map((/** @type {any} */ x) => x.genre_id));
		for (const x of genres) if (ids.has(x.id) && x.parent_id) ids.add(x.parent_id);
		return ids;
	}

	const shown = $derived.by(() => {
		if (tab === 'mine')
			return [...gigs, ...pastApplied].filter((g) => applied.has(g.id)).sort((a, b) => a.gig_date.localeCompare(b.gig_date));
		const list = gigs.filter(
			(g) => (!city || g.venues?.city === city) && (!genre || genreFamily(g).has(Number(genre)))
		);
		// Featured gigs first, then by date
		return [...list.filter(isBoosted), ...list.filter((g) => !isBoosted(g))];
	});
</script>

<svelte:head><title>Gigs · Backline</title></svelte:head>

<h1>Open gigs</h1>
<p class="muted">Venues post open slots here. Apply in one tap and the venue sees your profile.</p>

{#if auth.user}
	<div class="tabs" role="tablist">
		<button role="tab" aria-selected={tab === 'open'} onclick={() => (tab = 'open')}>Open gigs</button>
		<button role="tab" aria-selected={tab === 'mine'} onclick={() => (tab = 'mine')}
			>My applications{applied.size ? ` (${applied.size})` : ''}</button
		>
	</div>
{/if}

{#if tab === 'open'}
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
	</div>
{/if}

{#if error}<p class="error" role="alert">{error}</p>{/if}

{#if loading}
	<p class="muted">Loading gigs…</p>
{:else if !shown.length}
	<p class="muted">
		{tab === 'mine'
			? "You haven't applied to any gigs yet."
			: 'No open gigs match right now. Venues post new slots often, so check back soon.'}
	</p>
{:else}
	<div class="grid">
		{#each shown as g (g.id)}
			<GigCard
				gig={g}
				{genreName}
				application={applied.get(g.id) ?? null}
				isOwner={ownedVenues.has(g.venue_id)}
				onchange={() => load(auth.user?.id ?? null)}
			/>
		{/each}
	</div>
{/if}

<AdSlot placement="gigs-bottom" />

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
		margin-bottom: 20px;
	}
</style>
