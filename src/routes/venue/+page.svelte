<script>
	import { page } from '$app/state';
	import { resolve } from '$app/paths';
	import { supabase, configured } from '#lib/supabase.js';
	import { auth } from '#lib/auth.svelte.js';
	import { loadLookups } from '#lib/lookups.js';
	import { friendlyError } from '#lib/errors.js';
	import { safeLink } from '#lib/embeds.js';
	import { GIG_SELECT, today, isFeatured, myApplications } from '#lib/gigs.js';
	import AdSlot from '#lib/components/AdSlot.svelte';
	import GigCard from '#lib/components/GigCard.svelte';
	import Stars from '#lib/components/Stars.svelte';

	const id = $derived(page.url.searchParams.get('id'));

	/** @type {any} */
	let v = $state(null);
	/** @type {any} */
	let ratings = $state(null);
	/** @type {any[]} */
	let reviews = $state([]);
	/** @type {any[]} */
	let gigs = $state([]);
	/** @type {Map<string, any>} */
	let applied = $state(new Map());
	/** @type {any} */
	let myClaim = $state(null);
	let names = $state(new Map());
	let genreName = $state(new Map());
	let loading = $state(true);
	let error = $state('');

	$effect(() => {
		if (!configured || !id) {
			loading = false;
			return;
		}
		if (!auth.ready) return;
		load(id, auth.user?.id ?? null);
	});

	/**
	 * @param {string} vid
	 * @param {string | null} uid
	 */
	async function load(vid, uid) {
		error = '';
		try {
			const [lk, res, rt, rv, gg] = await Promise.all([
				loadLookups(),
				supabase.from('venues').select('*, venue_genres(genre_id)').eq('id', vid).maybeSingle(),
				supabase.from('venue_ratings').select('*').eq('venue_id', vid).maybeSingle(),
				supabase.from('venue_reviews').select('*').eq('venue_id', vid).order('updated_at', { ascending: false }).limit(50),
				supabase.from('gigs').select(GIG_SELECT).eq('venue_id', vid).eq('status', 'open').gte('gig_date', today()).order('gig_date')
			]);
			for (const r of [res, rt, rv, gg]) if (r.error) throw r.error;
			genreName = new Map(lk.genres.map((g) => [g.id, g.name]));
			v = res.data;
			ratings = rt.data;
			reviews = rv.data ?? [];
			gigs = gg.data ?? [];
			const ids = reviews.map((r) => r.reviewer_id);
			if (ids.length) {
				const p = await supabase.from('profiles').select('id, display_name').in('id', ids);
				names = new Map((p.data ?? []).map((x) => [x.id, x.display_name || 'Musician']));
			}
			if (uid) {
				applied = await myApplications(uid);
				const c = await supabase.from('venue_claims').select('status').eq('venue_id', vid).eq('user_id', uid).maybeSingle();
				myClaim = c.data;
				const mine = reviews.find((r) => r.reviewer_id === uid);
				if (mine) review = { overall: mine.overall, paid_on_time: mine.paid_on_time, sound: mine.sound, crowd: mine.crowd, comment: mine.comment, played_on: mine.played_on ?? '' };
			}
		} catch (e) {
			error = friendlyError(e);
		} finally {
			loading = false;
		}
	}

	const isOwner = $derived(!!auth.user && v?.claimed_by === auth.user.id);
	const myReview = $derived(reviews.find((r) => r.reviewer_id === auth.user?.id));

	/** @param {boolean | null} b */
	const yesNo = (b) => (b == null ? 'Unknown' : b ? 'Yes' : 'No');
	const website = $derived(v?.website ? safeLink(v.website) : null);

	// --- Review form ---
	let review = $state({
		overall: /** @type {number | null} */ (null),
		paid_on_time: /** @type {number | null} */ (null),
		sound: /** @type {number | null} */ (null),
		crowd: /** @type {number | null} */ (null),
		comment: '',
		played_on: ''
	});
	let reviewOpen = $state(false);
	let reviewBusy = $state(false);
	let reviewMsg = $state('');

	/** @param {SubmitEvent} e */
	async function saveReview(e) {
		e.preventDefault();
		if (!auth.user || !v || !review.overall) return;
		reviewBusy = true;
		reviewMsg = '';
		const { error: err } = await supabase.from('venue_reviews').upsert({
			venue_id: v.id,
			reviewer_id: auth.user.id,
			...review,
			played_on: review.played_on || null
		});
		reviewBusy = false;
		if (err) reviewMsg = friendlyError(err);
		else {
			reviewOpen = false;
			load(v.id, auth.user.id);
		}
	}

	async function deleteReview() {
		if (!auth.user || !v) return;
		await supabase.from('venue_reviews').delete().eq('venue_id', v.id).eq('reviewer_id', auth.user.id);
		review = { overall: null, paid_on_time: null, sound: null, crowd: null, comment: '', played_on: '' };
		load(v.id, auth.user.id);
	}

	// --- Claim form ---
	let claimOpen = $state(false);
	let claim = $state({ contact_name: '', role: 'Owner', phone: '', message: '' });
	let claimBusy = $state(false);
	let claimErr = $state('');

	/** @param {SubmitEvent} e */
	async function sendClaim(e) {
		e.preventDefault();
		if (!auth.user || !v) return;
		claimBusy = true;
		claimErr = '';
		const { error: err } = await supabase.from('venue_claims').insert({ venue_id: v.id, user_id: auth.user.id, ...claim });
		claimBusy = false;
		if (err) claimErr = friendlyError(err);
		else {
			myClaim = { status: 'pending' };
			claimOpen = false;
		}
	}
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
	{:else if !v.details_verified}
		<p class="notice small">
			Basic listing from public sources{#if safeLink(v.source_url ?? '')}&nbsp;(<a href={safeLink(v.source_url)} target="_blank" rel="noopener noreferrer nofollow">source</a>){/if}.
			The venue hasn't confirmed these details yet, so check before you pitch.
		</p>
	{/if}
	<div class="title">
		<div>
			<h1>{v.name} {#if isFeatured(v)}<span class="badge">Featured</span>{/if}</h1>
			<p class="muted">
				<span class="cap">{v.venue_type}</span> · {v.address ? v.address + ', ' : ''}{v.city}, {v.state}
			</p>
			{#if ratings}
				<p><Stars value={ratings.overall} /> <span class="muted small">from {ratings.review_count} musician review{ratings.review_count === 1 ? '' : 's'}</span></p>
			{/if}
		</div>
		{#if isOwner}
			<a class="btn primary" href={resolve(`venue/manage/?id=${v.id}`)}>Manage this venue</a>
		{/if}
	</div>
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

	<section class="block">
		<h2>Open gigs here</h2>
		{#if gigs.length}
			<div class="grid">
				{#each gigs as g (g.id)}
					<GigCard
						gig={g}
						{genreName}
						showVenue={false}
						{isOwner}
						application={applied.get(g.id) ?? null}
						onchange={() => load(v.id, auth.user?.id ?? null)}
					/>
				{/each}
			</div>
		{:else}
			<p class="muted">No open slots posted right now.</p>
		{/if}
	</section>

	<section class="block">
		<h2>What musicians say</h2>
		{#if ratings}
			<div class="card scores">
				<div><span class="muted small">Overall</span><Stars value={ratings.overall} /></div>
				{#if ratings.paid_on_time != null}<div><span class="muted small">Paid on time</span><Stars value={ratings.paid_on_time} /></div>{/if}
				{#if ratings.sound != null}<div><span class="muted small">Sound</span><Stars value={ratings.sound} /></div>{/if}
				{#if ratings.crowd != null}<div><span class="muted small">Crowd</span><Stars value={ratings.crowd} /></div>{/if}
			</div>
		{/if}

		{#if auth.user && !isOwner}
			{#if reviewOpen}
				<form class="card review-form" onsubmit={saveReview}>
					<h3>{myReview ? 'Edit your review' : 'Review this venue'}</h3>
					<p class="muted small">How did the venue treat you as a performer?</p>
					<Stars name="overall" label="Overall" required bind:value={review.overall} />
					<Stars name="paid" label="Paid on time" bind:value={review.paid_on_time} />
					<Stars name="sound" label="Sound and stage" bind:value={review.sound} />
					<Stars name="crowd" label="Crowd" bind:value={review.crowd} />
					<div class="field">
						<label for="played">When did you play here? (optional)</label>
						<input id="played" type="date" max={today()} bind:value={review.played_on} />
					</div>
					<div class="field">
						<label for="comment">Tips for other musicians</label>
						<textarea id="comment" maxlength="1500" bind:value={review.comment}></textarea>
					</div>
					<div class="row">
						<button class="btn primary" disabled={reviewBusy || !review.overall}>{reviewBusy ? 'Saving…' : 'Post review'}</button>
						<button type="button" class="btn" onclick={() => (reviewOpen = false)}>Cancel</button>
					</div>
					{#if reviewMsg}<p class="error small" role="alert">{reviewMsg}</p>{/if}
				</form>
			{:else}
				<p>
					<button class="btn" onclick={() => (reviewOpen = true)}>{myReview ? 'Edit your review' : 'Played here? Leave a review'}</button>
					{#if myReview}<button class="linkbtn small" onclick={deleteReview}>Delete my review</button>{/if}
				</p>
			{/if}
		{:else if !auth.user}
			<p class="muted small"><a href={resolve('/login')}>Sign in</a> to review this venue.</p>
		{/if}

		{#each reviews as r (r.reviewer_id)}
			<article class="review">
				<div class="rhead">
					<Stars value={r.overall} />
					<a href={resolve(`musician/?id=${r.reviewer_id}`)}><strong>{names.get(r.reviewer_id) ?? 'Musician'}</strong></a>
					{#if r.played_on}<span class="muted small">played {new Date(r.played_on + 'T12:00').toLocaleDateString([], { month: 'short', year: 'numeric' })}</span>{/if}
				</div>
				{#if r.comment}<p>{r.comment}</p>{/if}
			</article>
		{:else}
			<p class="muted">No reviews yet.</p>
		{/each}
	</section>

	<section class="block owner">
		{#if isOwner}
			<p class="muted small">You manage this listing.</p>
		{:else if v.claimed_by}
			<p class="muted small">This listing is managed by the venue.</p>
		{:else if myClaim}
			<p class="notice small">
				Your request to manage this venue is {myClaim.status}. {myClaim.status === 'pending' ? "We'll verify it and get back to you." : ''}
			</p>
		{:else if !v.is_sample}
			{#if !auth.user}
				<p class="muted small">Own or book this venue? <a href={resolve('/login')}>Sign in</a> to claim it.</p>
			{:else if claimOpen}
				<form class="card claim" onsubmit={sendClaim}>
					<h3>Claim this venue</h3>
					<p class="muted small">Once verified, you can edit this listing, post open gigs and see who applies.</p>
					<div class="field"><label for="cn">Your name</label><input id="cn" required maxlength="100" bind:value={claim.contact_name} /></div>
					<div class="field">
						<label for="cr">Your role</label>
						<select id="cr" bind:value={claim.role}>
							<option>Owner</option><option>Manager</option><option>Talent buyer / booker</option><option>Other</option>
						</select>
					</div>
					<div class="field"><label for="cp">Phone at the venue</label><input id="cp" type="tel" maxlength="30" bind:value={claim.phone} /></div>
					<div class="field"><label for="cm">Anything that helps us verify you</label><textarea id="cm" maxlength="1000" bind:value={claim.message}></textarea></div>
					<div class="row">
						<button class="btn primary" disabled={claimBusy}>{claimBusy ? 'Sending…' : 'Send request'}</button>
						<button type="button" class="btn" onclick={() => (claimOpen = false)}>Cancel</button>
					</div>
					{#if claimErr}<p class="error small" role="alert">{claimErr}</p>{/if}
				</form>
			{:else}
				<p class="muted small">Own or book this venue? <button class="linkbtn" onclick={() => (claimOpen = true)}>Claim this listing</button></p>
			{/if}
		{/if}
	</section>

	<AdSlot placement="venue-bottom" />
{/if}
{#if error}<p class="error" role="alert">{error}</p>{/if}

<style>
	.cap {
		text-transform: capitalize;
	}
	.title {
		display: flex;
		justify-content: space-between;
		align-items: start;
		gap: 12px;
		flex-wrap: wrap;
	}
	.title p {
		margin: 0 0 6px;
	}
	.badge {
		vertical-align: middle;
		padding: 2px 10px;
		border-radius: 999px;
		background: var(--accent);
		color: var(--on-accent);
		font-size: 0.8rem;
		font-weight: 700;
	}
	.info {
		margin-top: 20px;
	}
	.block {
		margin-top: 32px;
	}
	h2 {
		font-size: 1.15rem;
	}
	h3 {
		font-size: 1.05rem;
		margin: 0 0 4px;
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
	.scores {
		display: flex;
		flex-wrap: wrap;
		gap: 12px 32px;
		margin-bottom: 16px;
	}
	.scores div {
		display: grid;
	}
	.review-form,
	.claim {
		max-width: 560px;
		margin-bottom: 16px;
	}
	.row {
		display: flex;
		gap: 8px;
		flex-wrap: wrap;
	}
	.review {
		border-top: 1px solid var(--border);
		padding: 12px 0;
	}
	.review p {
		margin: 6px 0 0;
		white-space: pre-line;
	}
	.rhead {
		display: flex;
		align-items: center;
		gap: 10px;
		flex-wrap: wrap;
	}
	.linkbtn {
		background: none;
		border: 0;
		padding: 0 6px;
		min-height: 44px;
		color: var(--accent-strong);
		text-decoration: underline;
		font: inherit;
		cursor: pointer;
	}
</style>
