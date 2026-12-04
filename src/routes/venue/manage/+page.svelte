<script>
	import { goto } from '$app/navigation';
	import { page } from '$app/state';
	import { resolve } from '$app/paths';
	import { supabase } from '#lib/supabase.js';
	import { auth } from '#lib/auth.svelte.js';
	import { loadLookups, SKILL_LABELS } from '#lib/lookups.js';
	import { friendlyError } from '#lib/errors.js';
	import { CITIES, cityCoords } from '#lib/places.js';
	import { today, formatGigDate, isBoosted } from '#lib/gigs.js';
	import GenrePicker from '#lib/components/GenrePicker.svelte';

	const id = $derived(page.url.searchParams.get('id'));

	const TYPES = ['bar', 'club', 'theater', 'brewery', 'coffee shop', 'restaurant', 'festival', 'other'];
	const PAY = ['door split', 'guarantee', 'tips', 'pay to play', 'varies'];

	/** @type {any} */
	let v = $state(null);
	let genreIds = $state(/** @type {number[]} */ ([]));
	/** @type {import('#lib/lookups.js').Genre[]} */
	let genres = $state([]);
	let instrumentName = $state(new Map());
	let genreName = $state(new Map());
	/** @type {any[]} */
	let gigs = $state([]);
	/** @type {Map<number, any>} */
	let applicants = $state(new Map());
	let loading = $state(true);
	let error = $state('');
	let tab = $state(/** @type {'gigs' | 'listing'} */ ('gigs'));

	$effect(() => {
		if (!auth.ready) return;
		if (!auth.user) {
			goto(resolve('/login'));
			return;
		}
		if (id) load(id);
	});

	/** @param {string} vid */
	async function load(vid) {
		error = '';
		try {
			const [lk, res] = await Promise.all([
				loadLookups(),
				supabase.from('venues').select('*, venue_genres(genre_id)').eq('id', vid).maybeSingle()
			]);
			if (res.error) throw res.error;
			genres = lk.genres;
			genreName = new Map(lk.genres.map((g) => [g.id, g.name]));
			instrumentName = new Map(lk.instruments.map((i) => [i.id, i.name]));
			v = res.data;
			if (!v || v.claimed_by !== auth.user?.id) return;
			genreIds = v.venue_genres.map((/** @type {any} */ g) => g.genre_id);
			await loadGigs(vid);
		} catch (e) {
			error = friendlyError(e);
		} finally {
			loading = false;
		}
	}

	/** @param {string} vid */
	async function loadGigs(vid) {
		const g = await supabase
			.from('gigs')
			.select('*, gig_genres(genre_id), gig_applications(id, applicant_id, note, status, created_at)')
			.eq('venue_id', vid)
			.order('gig_date', { ascending: false })
			.limit(100);
		if (g.error) throw g.error;
		gigs = g.data ?? [];
		const ids = [...new Set(gigs.flatMap((x) => x.gig_applications.map((/** @type {any} */ a) => a.applicant_id)))];
		if (ids.length) {
			const p = await supabase
				.from('profiles')
				.select('id, display_name, city, looking_for, profile_instruments(instrument_id, skill), profile_genres(genre_id)')
				.in('id', ids);
			applicants = new Map((p.data ?? []).map((x) => [x.id, x]));
		}
	}

	// ---------- Listing ----------
	let saving = $state(false);
	let savedMsg = $state('');

	/** @param {SubmitEvent} e */
	async function saveListing(e) {
		e.preventDefault();
		if (!v) return;
		saving = true;
		savedMsg = '';
		try {
			const c = cityCoords(v.city);
			const up = await supabase
				.from('venues')
				.update({
					name: v.name,
					venue_type: v.venue_type,
					address: v.address,
					city: v.city,
					lat: c?.lat ?? v.lat,
					lng: c?.lng ?? v.lng,
					capacity: v.capacity || null,
					all_ages: v.all_ages,
					pay_model: v.pay_model || null,
					has_pa: v.has_pa,
					has_backline: v.has_backline,
					has_sound_engineer: v.has_sound_engineer,
					stage_notes: v.stage_notes,
					booking_info: v.booking_info,
					website: v.website || null
				})
				.eq('id', v.id);
			if (up.error) throw up.error;
			const del = await supabase.from('venue_genres').delete().eq('venue_id', v.id);
			if (del.error) throw del.error;
			if (genreIds.length) {
				const ins = await supabase.from('venue_genres').insert(genreIds.map((genre_id) => ({ venue_id: v.id, genre_id })));
				if (ins.error) throw ins.error;
			}
			savedMsg = 'Saved';
		} catch (err) {
			savedMsg = friendlyError(err);
		}
		saving = false;
	}

	// ---------- New gig ----------
	let showNew = $state(false);
	let gig = $state({ title: '', gig_date: '', start_time: '', set_length_min: /** @type {number | null} */ (null), pay_notes: '', description: '' });
	let gigGenres = $state(/** @type {number[]} */ ([]));
	let posting = $state(false);
	let postErr = $state('');

	/** @param {SubmitEvent} e */
	async function postGig(e) {
		e.preventDefault();
		if (!v || !auth.user) return;
		posting = true;
		postErr = '';
		try {
			const { data, error: err } = await supabase
				.from('gigs')
				.insert({ ...gig, set_length_min: gig.set_length_min || null, venue_id: v.id, posted_by: auth.user.id })
				.select('id')
				.single();
			if (err) throw err;
			if (gigGenres.length) {
				const gg = await supabase.from('gig_genres').insert(gigGenres.map((genre_id) => ({ gig_id: data.id, genre_id })));
				if (gg.error) throw gg.error;
			}
			gig = { title: '', gig_date: '', start_time: '', set_length_min: null, pay_notes: '', description: '' };
			gigGenres = [];
			showNew = false;
			await loadGigs(v.id);
		} catch (err) {
			postErr = friendlyError(err);
		}
		posting = false;
	}

	/**
	 * @param {any} g
	 * @param {'open' | 'filled' | 'cancelled'} status
	 */
	async function setGigStatus(g, status) {
		const { error: err } = await supabase.from('gigs').update({ status }).eq('id', g.id);
		if (err) error = friendlyError(err);
		else g.status = status;
	}

	/**
	 * @param {any} a
	 * @param {'accepted' | 'declined' | 'pending'} status
	 */
	async function answer(a, status) {
		const { error: err } = await supabase.from('gig_applications').update({ status }).eq('id', a.id);
		if (err) error = friendlyError(err);
		else a.status = status;
	}

	const upcoming = $derived(gigs.filter((g) => g.gig_date >= today()).sort((a, b) => a.gig_date.localeCompare(b.gig_date)));
	const past = $derived(gigs.filter((g) => g.gig_date < today()));
</script>

<svelte:head><title>Manage venue · Backline</title></svelte:head>

{#if loading}
	<p class="muted">Loading…</p>
{:else if !v}
	<h1>Venue not found</h1>
{:else if v.claimed_by !== auth.user?.id}
	<h1>{v.name}</h1>
	<p>You don't manage this venue. <a href={resolve(`venue/?id=${v.id}`)}>Back to the listing</a></p>
{:else}
	<p class="small"><a href={resolve(`venue/?id=${v.id}`)}>← View public listing</a></p>
	<h1>Manage {v.name}</h1>

	<div class="tabs" role="tablist">
		<button role="tab" aria-selected={tab === 'gigs'} onclick={() => (tab = 'gigs')}>Gigs and applicants</button>
		<button role="tab" aria-selected={tab === 'listing'} onclick={() => (tab = 'listing')}>Edit listing</button>
	</div>

	{#if tab === 'gigs'}
		{#if showNew}
			<form class="card stack" onsubmit={postGig}>
				<h2>Post an open slot</h2>
				<div class="field">
					<label for="gt">What are you looking for?</label>
					<input id="gt" required minlength="3" maxlength="120" placeholder="e.g. Indie or folk opener, Friday night" bind:value={gig.title} />
				</div>
				<div class="row3">
					<div class="field"><label for="gd">Date</label><input id="gd" type="date" required min={today()} bind:value={gig.gig_date} /></div>
					<div class="field"><label for="gs">Start time</label><input id="gs" maxlength="20" placeholder="9:00 PM" bind:value={gig.start_time} /></div>
					<div class="field"><label for="gl">Set length (min)</label><input id="gl" type="number" min="10" max="300" bind:value={gig.set_length_min} /></div>
				</div>
				<div class="field"><label for="gp">Pay</label><input id="gp" maxlength="200" placeholder="e.g. $150 guarantee, or 70/30 door split" bind:value={gig.pay_notes} /></div>
				<div class="field"><label for="gdesc">Details</label><textarea id="gdesc" maxlength="2000" bind:value={gig.description}></textarea></div>
				<div class="field"><span class="label">Genres</span><GenrePicker {genres} bind:selected={gigGenres} max={5} /></div>
				<div class="row">
					<button class="btn primary" disabled={posting}>{posting ? 'Posting…' : 'Post gig'}</button>
					<button type="button" class="btn" onclick={() => (showNew = false)}>Cancel</button>
				</div>
				{#if postErr}<p class="error small" role="alert">{postErr}</p>{/if}
			</form>
		{:else}
			<button class="btn primary" onclick={() => (showNew = true)}>+ Post an open slot</button>
		{/if}

		<h2 class="section">Upcoming</h2>
		{#each upcoming as g (g.id)}
			{@render gigBlock(g)}
		{:else}
			<p class="muted">No upcoming gigs posted.</p>
		{/each}

		{#if past.length}
			<details class="section">
				<summary>Past gigs ({past.length})</summary>
				{#each past as g (g.id)}{@render gigBlock(g)}{/each}
			</details>
		{/if}
	{:else}
		<form class="card stack" onsubmit={saveListing}>
			<div class="field"><label for="vn">Venue name</label><input id="vn" required maxlength="120" bind:value={v.name} /></div>
			<div class="row3">
				<div class="field">
					<label for="vt">Type</label>
					<select id="vt" bind:value={v.venue_type}>{#each TYPES as t (t)}<option value={t}>{t}</option>{/each}</select>
				</div>
				<div class="field">
					<label for="vc">City</label>
					<select id="vc" bind:value={v.city}>
						{#if !cityCoords(v.city)}<option value={v.city}>{v.city}</option>{/if}
						{#each CITIES as c (c.name)}<option>{c.name}</option>{/each}
					</select>
				</div>
				<div class="field"><label for="vcap">Capacity</label><input id="vcap" type="number" min="1" bind:value={v.capacity} /></div>
			</div>
			<div class="field"><label for="va">Street address</label><input id="va" maxlength="200" bind:value={v.address} /></div>
			<div class="row3">
				<div class="field">
					<label for="vp">How acts get paid</label>
					<select id="vp" bind:value={v.pay_model}>
						<option value={null}>Not specified</option>
						{#each PAY as p (p)}<option value={p}>{p}</option>{/each}
					</select>
				</div>
				<div class="field">
					<label for="vaa">All ages?</label>
					<select id="vaa" bind:value={v.all_ages}>
						<option value={null}>Not specified</option><option value={true}>Yes</option><option value={false}>No, 21+ or 18+</option>
					</select>
				</div>
			</div>
			<fieldset class="field">
				<legend>What you provide</legend>
				<label class="check"><input type="checkbox" bind:checked={v.has_pa} /> PA system</label>
				<label class="check"><input type="checkbox" bind:checked={v.has_backline} /> Backline (drums, amps)</label>
				<label class="check"><input type="checkbox" bind:checked={v.has_sound_engineer} /> Sound engineer</label>
			</fieldset>
			<div class="field"><label for="vs">Stage and load-in notes</label><textarea id="vs" maxlength="1000" bind:value={v.stage_notes}></textarea></div>
			<div class="field"><label for="vb">How to book you</label><textarea id="vb" maxlength="1000" bind:value={v.booking_info}></textarea></div>
			<div class="field"><label for="vw">Website</label><input id="vw" type="url" maxlength="300" bind:value={v.website} /></div>
			<div class="field"><span class="label">Genres you book</span><GenrePicker {genres} bind:selected={genreIds} max={10} /></div>
			<div class="row">
				<button class="btn primary" disabled={saving}>{saving ? 'Saving…' : 'Save listing'}</button>
				{#if savedMsg}<span role="status" class:ok={savedMsg === 'Saved'} class:error={savedMsg !== 'Saved'}>{savedMsg}</span>{/if}
			</div>
		</form>
	{/if}
{/if}
{#if error}<p class="error" role="alert">{error}</p>{/if}

{#snippet gigBlock(/** @type {any} */ g)}
	<article class="card gig">
		<div class="ghead">
			<div>
				<strong>{formatGigDate(g.gig_date)}{g.start_time ? ` · ${g.start_time}` : ''}</strong>
				<h3>{g.title}</h3>
				<p class="muted small">
					{g.status === 'open' ? 'Open' : g.status === 'filled' ? 'Filled' : 'Cancelled'}
					{#if isBoosted(g)}· Featured{/if}
					{#if g.pay_notes}· {g.pay_notes}{/if}
				</p>
			</div>
			<div class="row">
				{#if g.status === 'open'}
					<button class="btn" onclick={() => setGigStatus(g, 'filled')}>Mark filled</button>
					<button class="btn" onclick={() => setGigStatus(g, 'cancelled')}>Cancel</button>
				{:else}
					<button class="btn" onclick={() => setGigStatus(g, 'open')}>Reopen</button>
				{/if}
			</div>
		</div>
		<h4>{g.gig_applications.length} applicant{g.gig_applications.length === 1 ? '' : 's'}</h4>
		{#each g.gig_applications as a (a.id)}
			{@const p = applicants.get(a.applicant_id)}
			<div class="app">
				<div class="who">
					<a href={resolve(`musician/?id=${a.applicant_id}`)}><strong>{p?.display_name ?? 'Musician'}</strong></a>
					<span class="muted small">{p?.city ?? ''}</span>
					{#if p?.looking_for}<div class="small">{p.looking_for}</div>{/if}
					<ul class="chips">
						{#each p?.profile_instruments ?? [] as pi (pi.instrument_id)}
							<li class="chip accent">{instrumentName.get(pi.instrument_id)} · {SKILL_LABELS[pi.skill]}</li>
						{/each}
						{#each (p?.profile_genres ?? []).slice(0, 4) as pg (pg.genre_id)}<li class="chip">{genreName.get(pg.genre_id)}</li>{/each}
					</ul>
					{#if a.note}<p class="note">“{a.note}”</p>{/if}
				</div>
				<div class="row">
					{#if a.status === 'pending'}
						<button class="btn primary" onclick={() => answer(a, 'accepted')}>Book them</button>
						<button class="btn" onclick={() => answer(a, 'declined')}>Pass</button>
					{:else}
						<span class="status {a.status}">{a.status === 'accepted' ? 'Booked' : 'Passed'}</span>
						<button class="linkbtn small" onclick={() => answer(a, 'pending')}>Undo</button>
					{/if}
					<a class="btn" href={resolve(`messages/?with=${a.applicant_id}`)}>Message</a>
				</div>
			</div>
		{:else}
			<p class="muted small">No applications yet.</p>
		{/each}
	</article>
{/snippet}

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
	.stack {
		max-width: 760px;
	}
	.row3 {
		display: grid;
		gap: 0 12px;
		grid-template-columns: repeat(auto-fit, minmax(160px, 1fr));
	}
	.row {
		display: flex;
		gap: 8px;
		flex-wrap: wrap;
		align-items: center;
	}
	.label {
		display: block;
		font-weight: 600;
		margin-bottom: 4px;
	}
	fieldset {
		border: 0;
		padding: 0;
	}
	legend {
		font-weight: 600;
		margin-bottom: 4px;
	}
	.check {
		display: flex;
		align-items: center;
		gap: 8px;
		min-height: 40px;
		font-weight: 400;
	}
	.check input {
		width: 20px;
		min-height: 20px;
	}
	.section {
		margin-top: 28px;
	}
	summary {
		cursor: pointer;
		font-weight: 600;
		min-height: 44px;
		display: flex;
		align-items: center;
	}
	.gig {
		margin-bottom: 16px;
	}
	.ghead {
		display: flex;
		justify-content: space-between;
		gap: 12px;
		flex-wrap: wrap;
	}
	.ghead h3 {
		margin: 2px 0;
		font-size: 1.1rem;
	}
	.ghead p {
		margin: 0;
	}
	h4 {
		margin: 16px 0 8px;
		font-size: 0.95rem;
	}
	.app {
		display: flex;
		justify-content: space-between;
		gap: 12px;
		flex-wrap: wrap;
		padding: 12px 0;
		border-top: 1px solid var(--border);
	}
	.who {
		display: grid;
		gap: 4px;
		flex: 1 1 260px;
	}
	.note {
		margin: 0;
		font-style: italic;
	}
	.status {
		font-weight: 700;
	}
	.status.accepted {
		color: var(--ok);
	}
	.status.declined {
		color: var(--muted);
	}
	.ok {
		color: var(--ok);
		font-weight: 600;
	}
	.linkbtn {
		background: none;
		border: 0;
		min-height: 44px;
		color: var(--accent-strong);
		text-decoration: underline;
		font: inherit;
		cursor: pointer;
	}
</style>
