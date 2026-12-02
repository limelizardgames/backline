<script>
	import { friendlyError } from '#lib/errors.js';
	import { page } from '$app/state';
	import { resolve } from '$app/paths';
	import { supabase, configured } from '#lib/supabase.js';
	import { auth } from '#lib/auth.svelte.js';
	import { loadLookups, SKILL_LABELS } from '#lib/lookups.js';
	import MediaEmbed from '#lib/components/MediaEmbed.svelte';
	import AdSlot from '#lib/components/AdSlot.svelte';

	const id = $derived(page.url.searchParams.get('id'));

	/** @type {any} */
	let p = $state(null);
	let instrumentName = $state(new Map());
	let genreName = $state(new Map());
	let loading = $state(true);
	let error = $state('');
	let reportOpen = $state(false);
	let reportText = $state('');
	let actionMsg = $state('');

	$effect(() => {
		if (configured && id) load(id);
		else loading = false;
	});

	/** @param {string} pid */
	async function load(pid) {
		error = '';
		try {
			await loadData(pid);
		} catch (e) {
			error = friendlyError(e);
		} finally {
			loading = false;
		}
	}

	/** @param {string} pid */
	async function loadData(pid) {
		loading = true;
		const [lk, res] = await Promise.all([
			loadLookups(),
			supabase
				.from('profiles')
				.select('*, profile_genres(genre_id), profile_instruments(instrument_id, skill)')
				.eq('id', pid)
				.maybeSingle()
		]);
		instrumentName = new Map(lk.instruments.map((i) => [i.id, i.name]));
		genreName = new Map(lk.genres.map((g) => [g.id, g.name]));
		if (res.error) error = friendlyError(res.error);
		p = res.data;
		loading = false;
	}

	const isMe = $derived(auth.user?.id === p?.id);

	async function block() {
		if (!auth.user || !p) return;
		const { error: err } = await supabase.from('blocks').insert({ blocker_id: auth.user.id, blocked_id: p.id });
		actionMsg = err ? err.message : `Blocked. ${p.display_name} can no longer message you.`;
	}

	/** @param {SubmitEvent} e */
	async function report(e) {
		e.preventDefault();
		if (!auth.user || !p) return;
		const { error: err } = await supabase
			.from('reports')
			.insert({ reporter_id: auth.user.id, target_profile_id: p.id, reason: reportText });
		actionMsg = err ? err.message : 'Thanks. We will review this report.';
		reportOpen = false;
		reportText = '';
	}
</script>

<svelte:head><title>{p?.display_name ?? 'Musician'} · Backline</title></svelte:head>

{#if loading}
	<p class="muted">Loading…</p>
{:else if !p}
	<h1>Musician not found</h1>
	<p><a href={resolve('/musicians')}>Back to search</a></p>
{:else}
	<div class="layout">
		<section class="main">
			<h1>{p.display_name}</h1>
			<p class="muted">
				{p.city || 'Location not set'}{#if p.travel_radius_mi}&nbsp;· travels {p.travel_radius_mi} mi{/if}{#if p.years_playing != null}&nbsp;· {p.years_playing} years playing{/if}
			</p>
			{#if p.looking_for}<p class="looking">{p.looking_for}</p>{/if}

			<div class="actions">
				{#if isMe}
					<a class="btn" href={resolve('/profile')}>Edit profile</a>
				{:else if auth.user}
					<a class="btn primary" href={resolve(`messages/?with=${p.id}`)}>Message</a>
				{:else}
					<a class="btn primary" href={resolve('/login')}>Sign in to message</a>
				{/if}
			</div>

			{#if p.bio}<p class="bio">{p.bio}</p>{/if}
			{#if p.influences}<p><strong>Influences:</strong> {p.influences}</p>{/if}

			{#if p.media_links?.length}
				<h2>Listen</h2>
				<div class="media">
					{#each p.media_links as l (l)}<MediaEmbed link={l} />{/each}
				</div>
			{/if}
		</section>

		<aside class="card side">
			<h2>Plays</h2>
			{#if p.profile_instruments.length}
				<ul class="plain">
					{#each p.profile_instruments as pi (pi.instrument_id)}
						<li>
							<strong>{instrumentName.get(pi.instrument_id)}</strong>
							<span class="muted">· {SKILL_LABELS[pi.skill]} ({pi.skill}/5)</span>
						</li>
					{/each}
				</ul>
			{:else}<p class="muted">Not listed yet.</p>{/if}

			<h2>Genres</h2>
			<ul class="chips">
				{#each p.profile_genres as g (g.genre_id)}<li class="chip">{genreName.get(g.genre_id)}</li>{/each}
			</ul>

			{#if p.availability?.length}
				<h2>Available for</h2>
				<ul class="chips">
					{#each p.availability as a (a)}<li class="chip accent">{a}</li>{/each}
				</ul>
			{/if}

			{#if auth.user && !isMe}
				<div class="safety small">
					<button class="linkbtn" onclick={() => (reportOpen = !reportOpen)}>Report</button>
					<button class="linkbtn" onclick={block}>Block</button>
				</div>
				{#if reportOpen}
					<form onsubmit={report}>
						<label for="reason">What's wrong?</label>
						<textarea id="reason" required maxlength="1000" bind:value={reportText}></textarea>
						<button class="btn">Send report</button>
					</form>
				{/if}
			{/if}
			{#if actionMsg}<p class="small" role="status">{actionMsg}</p>{/if}
		</aside>
	</div>
	<AdSlot placement="profile-bottom" />
{/if}
{#if error}<p class="error" role="alert">{error}</p>{/if}

<style>
	.layout {
		display: grid;
		gap: 24px;
		grid-template-columns: minmax(0, 2fr) minmax(240px, 1fr);
		align-items: start;
	}
	@media (max-width: 760px) {
		.layout {
			grid-template-columns: 1fr;
		}
	}
	.looking {
		font-weight: 600;
		font-size: 1.1rem;
	}
	.actions {
		margin: 16px 0;
	}
	.bio {
		white-space: pre-line;
	}
	.media {
		display: grid;
		gap: 12px;
	}
	.side h2 {
		font-size: 1rem;
		margin-top: 16px;
	}
	.side h2:first-child {
		margin-top: 0;
	}
	.plain {
		list-style: none;
		padding: 0;
		margin: 0;
	}
	.safety {
		display: flex;
		gap: 16px;
		margin-top: 20px;
	}
	.linkbtn {
		background: none;
		border: 0;
		padding: 0;
		min-height: 44px;
		color: var(--muted);
		text-decoration: underline;
		font: inherit;
		cursor: pointer;
	}
</style>
