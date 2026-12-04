<script>
	import { resolve } from '$app/paths';
	import { supabase } from '#lib/supabase.js';
	import { auth } from '#lib/auth.svelte.js';
	import { friendlyError } from '#lib/errors.js';
	import { formatGigDate, isBoosted } from '#lib/gigs.js';

	/**
	 * @type {{
	 *   gig: any,
	 *   genreName: Map<number, string>,
	 *   application?: { id: number, status: string } | null,
	 *   isOwner?: boolean,
	 *   showVenue?: boolean,
	 *   onchange?: () => void
	 * }}
	 */
	let { gig, genreName, application = null, isOwner = false, showVenue = true, onchange } = $props();

	let noteOpen = $state(false);
	let note = $state('');
	let busy = $state(false);
	let error = $state('');

	async function apply() {
		if (!auth.user) return;
		busy = true;
		error = '';
		const { error: err } = await supabase
			.from('gig_applications')
			.insert({ gig_id: gig.id, applicant_id: auth.user.id, note: note.trim() });
		busy = false;
		if (err) error = friendlyError(err);
		else {
			noteOpen = false;
			onchange?.();
		}
	}

	async function withdraw() {
		if (!application) return;
		busy = true;
		const { error: err } = await supabase.from('gig_applications').delete().eq('id', application.id);
		busy = false;
		if (err) error = friendlyError(err);
		else onchange?.();
	}

	const statusText = /** @type {Record<string, string>} */ ({
		pending: 'Applied, waiting to hear back',
		accepted: 'You got the gig!',
		declined: 'Not this time'
	});
</script>

<article class="card gig" class:boosted={isBoosted(gig)}>
	<div class="when">
		<strong>{formatGigDate(gig.gig_date)}</strong>
		{#if gig.start_time}<span class="muted">{gig.start_time}</span>{/if}
		{#if isBoosted(gig)}<span class="badge">Featured</span>{/if}
	</div>
	<h3>{gig.title}</h3>
	{#if showVenue && gig.venues}
		<p class="muted small">
			<a href={resolve(`venue/?id=${gig.venues.id}`)}>{gig.venues.name}</a> · {gig.venues.city}
		</p>
	{/if}
	{#if gig.pay_notes || gig.set_length_min}
		<p class="small">
			{#if gig.pay_notes}<strong>Pay:</strong> {gig.pay_notes}{/if}
			{#if gig.pay_notes && gig.set_length_min}&nbsp;·{/if}
			{#if gig.set_length_min}{gig.set_length_min} min set{/if}
		</p>
	{/if}
	{#if gig.description}<p class="desc small">{gig.description}</p>{/if}
	<ul class="chips">
		{#each gig.gig_genres ?? [] as g (g.genre_id)}<li class="chip">{genreName.get(g.genre_id)}</li>{/each}
	</ul>

	<div class="actions">
		{#if gig.status !== 'open'}
			<span class="muted small">{gig.status === 'filled' ? 'This slot is filled' : 'Cancelled'}</span>
		{:else if isOwner}
			<span class="muted small">Your venue's gig</span>
		{:else if application}
			<span class="status {application.status}" role="status">{statusText[application.status]}</span>
			{#if application.status === 'pending'}
				<button class="linkbtn small" onclick={withdraw} disabled={busy}>Withdraw</button>
			{/if}
		{:else if !auth.user}
			<a class="btn primary" href={resolve('/login')}>Sign in to apply</a>
		{:else if noteOpen}
			<div class="apply">
				<label for="note-{gig.id}">Add a note (optional)</label>
				<textarea id="note-{gig.id}" maxlength="500" rows="2" placeholder="Band name, a link, why you fit" bind:value={note}></textarea>
				<div class="row">
					<button class="btn primary" onclick={apply} disabled={busy}>{busy ? 'Sending…' : 'Send application'}</button>
					<button class="btn" onclick={() => (noteOpen = false)}>Cancel</button>
				</div>
			</div>
		{:else}
			<button class="btn primary" onclick={apply} disabled={busy}>{busy ? 'Applying…' : 'Apply'}</button>
			<button class="linkbtn small" onclick={() => (noteOpen = true)}>Apply with a note</button>
		{/if}
	</div>
	{#if error}<p class="error small" role="alert">{error}</p>{/if}
</article>

<style>
	.gig {
		display: grid;
		gap: 6px;
		align-content: start;
	}
	.gig.boosted {
		border-color: var(--accent);
	}
	.when {
		display: flex;
		gap: 8px;
		align-items: center;
		flex-wrap: wrap;
	}
	h3 {
		margin: 0;
		font-size: 1.1rem;
	}
	p {
		margin: 0;
	}
	.desc {
		white-space: pre-line;
	}
	.badge {
		margin-left: auto;
		padding: 0 8px;
		border-radius: 999px;
		background: var(--accent);
		color: var(--on-accent);
		font-size: 0.75rem;
		font-weight: 700;
	}
	.actions {
		display: flex;
		align-items: center;
		gap: 12px;
		flex-wrap: wrap;
		margin-top: 6px;
	}
	.apply {
		width: 100%;
	}
	.row {
		display: flex;
		gap: 8px;
		margin-top: 8px;
	}
	.linkbtn {
		background: none;
		border: 0;
		padding: 0;
		min-height: 44px;
		color: var(--accent-strong);
		text-decoration: underline;
		font: inherit;
		cursor: pointer;
	}
	.status {
		font-weight: 600;
	}
	.status.accepted {
		color: var(--ok);
	}
	.status.declined {
		color: var(--muted);
	}
</style>
