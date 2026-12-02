<script>
	import { friendlyError } from '#lib/errors.js';
	import { page } from '$app/state';
	import { resolve } from '$app/paths';
	import { supabase, configured } from '#lib/supabase.js';
	import { loadLookups } from '#lib/lookups.js';
	import { safeLink } from '#lib/embeds.js';
	import AdSlot from '#lib/components/AdSlot.svelte';

	const id = $derived(page.url.searchParams.get('id'));

	/** @type {any} */
	let v = $state(null);
	let genreName = $state(new Map());
	let loading = $state(true);
	let error = $state('');

	$effect(() => {
		if (configured && id) load(id);
		else loading = false;
	});

	/** @param {string} vid */
	async function load(vid) {
		error = '';
		try {
			await loadData(vid);
		} catch (e) {
			error = friendlyError(e);
		} finally {
			loading = false;
		}
	}

	/** @param {string} vid */
	async function loadData(vid) {
		loading = true;
		const [lk, res] = await Promise.all([
			loadLookups(),
			supabase.from('venues').select('*, venue_genres(genre_id)').eq('id', vid).maybeSingle()
		]);
		genreName = new Map(lk.genres.map((g) => [g.id, g.name]));
		if (res.error) error = friendlyError(res.error);
		v = res.data;
		loading = false;
	}

	/** @param {boolean | null} b */
	const yesNo = (b) => (b == null ? 'Unknown' : b ? 'Yes' : 'No');
	const website = $derived(v?.website ? safeLink(v.website) : null);
</script>

<svelte:head><title>{v?.name ?? 'Venue'} · Backline</title></svelte:head>

{#if loading}
	<p class="muted">Loading…</p>
{:else if !v}
	<h1>Venue not found</h1>
	<p><a href={resolve('/venues')}>Back to venues</a></p>
{:else}
	{#if v.is_sample}
		<p class="notice">This is a sample listing for testing. It isn't a real venue.</p>
	{/if}
	<h1>{v.name}</h1>
	<p class="muted cap">
		{v.venue_type} · {v.address ? v.address + ', ' : ''}{v.city}, {v.state}
	</p>
	<ul class="chips">
		{#each v.venue_genres as g (g.genre_id)}<li class="chip accent">{genreName.get(g.genre_id)}</li>{/each}
	</ul>

	<div class="grid info">
		<section class="card">
			<h2>The room</h2>
			<dl>
				<dt>Capacity</dt><dd>{v.capacity ?? 'Unknown'}</dd>
				<dt>All ages</dt><dd>{yesNo(v.all_ages)}</dd>
				<dt>Pay</dt><dd class="cap">{v.pay_model ?? 'Unknown'}</dd>
			</dl>
		</section>
		<section class="card">
			<h2>Tech</h2>
			<dl>
				<dt>PA system</dt><dd>{yesNo(v.has_pa)}</dd>
				<dt>Backline</dt><dd>{yesNo(v.has_backline)}</dd>
				<dt>Sound engineer</dt><dd>{yesNo(v.has_sound_engineer)}</dd>
			</dl>
			{#if v.stage_notes}<p class="small">{v.stage_notes}</p>{/if}
		</section>
		<section class="card">
			<h2>Booking</h2>
			<p>{v.booking_info || 'No booking info yet.'}</p>
			{#if website}<p><a href={website} target="_blank" rel="noopener noreferrer nofollow">Venue website</a></p>{/if}
		</section>
	</div>
	<p class="muted small">Own this venue? Claiming listings is coming soon.</p>
	<AdSlot placement="venue-bottom" />
{/if}
{#if error}<p class="error" role="alert">{error}</p>{/if}

<style>
	.cap {
		text-transform: capitalize;
	}
	.info {
		margin-top: 20px;
	}
	h2 {
		font-size: 1.05rem;
	}
	dl {
		display: grid;
		grid-template-columns: auto 1fr;
		gap: 4px 16px;
		margin: 0;
	}
	dt {
		color: var(--muted);
	}
	dd {
		margin: 0;
		font-weight: 600;
	}
</style>
