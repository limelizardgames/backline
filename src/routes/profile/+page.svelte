<script>
	import { friendlyError } from '#lib/errors.js';
	import { goto } from '$app/navigation';
	import { resolve } from '$app/paths';
	import { supabase } from '#lib/supabase.js';
	import { auth } from '#lib/auth.svelte.js';
	import { loadLookups, AVAILABILITY, SKILL_LABELS } from '#lib/lookups.js';
	import { CITIES, cityCoords } from '#lib/places.js';
	import GenrePicker from '#lib/components/GenrePicker.svelte';
	import MediaEmbed from '#lib/components/MediaEmbed.svelte';

	/** @type {import('#lib/lookups.js').Genre[]} */
	let genres = $state([]);
	/** @type {import('#lib/lookups.js').Instrument[]} */
	let instruments = $state([]);

	let form = $state({
		display_name: '',
		bio: '',
		city: '',
		travel_radius_mi: 25,
		looking_for: '',
		availability: /** @type {string[]} */ ([]),
		years_playing: /** @type {number | null} */ (null),
		influences: ''
	});
	let genreIds = $state(/** @type {number[]} */ ([]));
	let plays = $state(/** @type {{ instrument_id: number, skill: number }[]} */ ([]));
	let links = $state(/** @type {string[]} */ ([]));
	let newLink = $state('');
	let addInstrument = $state('');

	/** @type {{ id: string, name: string }[]} */
	let managed = $state([]);
	let loading = $state(true);
	let saving = $state(false);
	let saved = $state(false);
	let error = $state('');

	$effect(() => {
		if (!auth.ready) return;
		if (!auth.user) {
			goto(resolve('/login'));
			return;
		}
		load(auth.user.id);
	});

	/** @param {string} id */
	async function load(id) {
		error = '';
		try {
			await loadData(id);
		} catch (e) {
			error = friendlyError(e);
		} finally {
			loading = false;
		}
	}

	/** @param {string} id */
	async function loadData(id) {
		try {
			const lk = await loadLookups();
			genres = lk.genres;
			instruments = lk.instruments;
			const { data, error: err } = await supabase
				.from('profiles')
				.select('*, profile_genres(genre_id), profile_instruments(instrument_id, skill)')
				.eq('id', id)
				.single();
			if (err) throw err;
			for (const k of /** @type {(keyof typeof form)[]} */ (Object.keys(form))) {
				// @ts-ignore copying matching columns
				form[k] = data[k] ?? form[k];
			}
			genreIds = data.profile_genres.map((/** @type {any} */ g) => g.genre_id);
			plays = data.profile_instruments;
			links = data.media_links ?? [];
			const mv = await supabase.from('venues').select('id, name').eq('claimed_by', id);
			managed = mv.data ?? [];
		} catch (/** @type {any} */ e) {
			error = friendlyError(e);
		}
		loading = false;
	}

	const instrumentName = $derived(new Map(instruments.map((i) => [i.id, i.name])));

	function addPlay() {
		const id = Number(addInstrument);
		if (id && !plays.some((p) => p.instrument_id === id)) plays = [...plays, { instrument_id: id, skill: 3 }];
		addInstrument = '';
	}

	function addLink() {
		const l = newLink.trim();
		if (l && links.length < 6 && !links.includes(l)) links = [...links, l];
		newLink = '';
	}

	/** @param {SubmitEvent} e */
	async function save(e) {
		e.preventDefault();
		if (!auth.user) return;
		saving = true;
		saved = false;
		error = '';
		const uid = auth.user.id;
		const c = cityCoords(form.city);
		try {
			const up = await supabase
				.from('profiles')
				.update({ ...form, lat: c?.lat ?? null, lng: c?.lng ?? null, media_links: links })
				.eq('id', uid);
			if (up.error) throw up.error;

			// Replace genre and instrument rows with what's on screen.
			const dg = await supabase.from('profile_genres').delete().eq('profile_id', uid);
			if (dg.error) throw dg.error;
			if (genreIds.length) {
				const ig = await supabase
					.from('profile_genres')
					.insert(genreIds.map((genre_id) => ({ profile_id: uid, genre_id })));
				if (ig.error) throw ig.error;
			}
			const di = await supabase.from('profile_instruments').delete().eq('profile_id', uid);
			if (di.error) throw di.error;
			if (plays.length) {
				const ii = await supabase
					.from('profile_instruments')
					.insert(plays.map((p) => ({ profile_id: uid, instrument_id: p.instrument_id, skill: p.skill })));
				if (ii.error) throw ii.error;
			}
			saved = true;
		} catch (/** @type {any} */ e) {
			error = friendlyError(e);
		}
		saving = false;
	}
</script>

<svelte:head><title>My profile · Backline</title></svelte:head>

<div class="head">
	<h1>My profile</h1>
	{#if auth.user}
		<a class="btn" href={resolve(`musician/?id=${auth.user.id}`)}>View public profile</a>
	{/if}
</div>

{#if managed.length}
	<div class="notice managed">
		<strong>Venues you manage:</strong>
		{#each managed as m (m.id)}<a href={resolve(`venue/manage/?id=${m.id}`)}>{m.name}</a>{/each}
	</div>
{/if}

{#if loading}
	<p class="muted">Loading…</p>
{:else}
	<form onsubmit={save} class="stack">
		<section class="card">
			<h2>The basics</h2>
			<div class="field">
				<label for="name">Name or stage name</label>
				<input id="name" required maxlength="60" bind:value={form.display_name} />
			</div>
			<div class="field">
				<label for="looking">What are you looking for?</label>
				<input
					id="looking"
					maxlength="120"
					placeholder="e.g. Drummer looking for a heavy rock band"
					bind:value={form.looking_for}
				/>
			</div>
			<div class="row">
				<div class="field">
					<label for="city">City</label>
					<select id="city" bind:value={form.city}>
						<option value="">Choose a city</option>
						{#each CITIES as c (c.name)}<option>{c.name}</option>{/each}
					</select>
				</div>
				<div class="field">
					<label for="radius">Will travel (miles)</label>
					<input id="radius" type="number" min="1" max="500" bind:value={form.travel_radius_mi} />
				</div>
				<div class="field">
					<label for="years">Years playing</label>
					<input id="years" type="number" min="0" max="90" bind:value={form.years_playing} />
				</div>
			</div>
			<fieldset class="field">
				<legend>Available for</legend>
				<div class="checks">
					{#each AVAILABILITY as a (a)}
						<label class="check"
							><input type="checkbox" value={a} bind:group={form.availability} /> {a}</label
						>
					{/each}
				</div>
			</fieldset>
			<div class="field">
				<label for="bio">About you</label>
				<textarea id="bio" maxlength="1500" bind:value={form.bio}></textarea>
			</div>
			<div class="field">
				<label for="infl">Influences</label>
				<input id="infl" maxlength="200" placeholder="Bands and artists you sound like" bind:value={form.influences} />
			</div>
		</section>

		<section class="card">
			<h2>What you play</h2>
			{#each plays as p, i (p.instrument_id)}
				<div class="play">
					<strong>{instrumentName.get(p.instrument_id)}</strong>
					<label class="sr-only" for="skill-{p.instrument_id}">Skill level</label>
					<select id="skill-{p.instrument_id}" bind:value={plays[i].skill}>
						{#each [1, 2, 3, 4, 5] as s (s)}<option value={s}>{s} · {SKILL_LABELS[s]}</option>{/each}
					</select>
					<button type="button" class="btn" onclick={() => (plays = plays.filter((_, j) => j !== i))}
						>Remove</button
					>
				</div>
			{/each}
			<div class="add">
				<label class="sr-only" for="add-inst">Add an instrument</label>
				<select id="add-inst" bind:value={addInstrument}>
					<option value="">Add an instrument…</option>
					{#each instruments.filter((x) => !plays.some((p) => p.instrument_id === x.id)) as inst (inst.id)}
						<option value={String(inst.id)}>{inst.name}</option>
					{/each}
				</select>
				<button type="button" class="btn" onclick={addPlay} disabled={!addInstrument}>Add</button>
			</div>
		</section>

		<section class="card">
			<h2>Genres</h2>
			<GenrePicker {genres} bind:selected={genreIds} />
		</section>

		<section class="card">
			<h2>Music and video</h2>
			<p class="muted small">Paste links from YouTube, Spotify or SoundCloud. Up to 6.</p>
			{#each links as l, i (l)}
				<div class="media">
					<MediaEmbed link={l} />
					<button type="button" class="btn" onclick={() => (links = links.filter((_, j) => j !== i))}
						>Remove</button
					>
				</div>
			{/each}
			{#if links.length < 6}
				<div class="add">
					<label class="sr-only" for="link">Link</label>
					<input id="link" type="url" placeholder="https://" bind:value={newLink} />
					<button type="button" class="btn" onclick={addLink} disabled={!newLink}>Add</button>
				</div>
			{/if}
		</section>

		<div class="savebar">
			<button class="btn primary" disabled={saving}>{saving ? 'Saving…' : 'Save profile'}</button>
			{#if saved}<span class="ok" role="status">Saved</span>{/if}
			{#if error}<span class="error" role="alert">{error}</span>{/if}
		</div>
	</form>
{/if}

<style>
	.managed {
		display: flex;
		flex-wrap: wrap;
		gap: 8px 16px;
		max-width: 760px;
	}
	.head {
		display: flex;
		justify-content: space-between;
		align-items: center;
		flex-wrap: wrap;
		gap: 12px;
		margin-bottom: 16px;
	}
	.stack {
		display: grid;
		gap: 16px;
		max-width: 760px;
	}
	.row {
		display: grid;
		gap: 0 12px;
		grid-template-columns: repeat(auto-fit, minmax(160px, 1fr));
	}
	fieldset {
		border: 0;
		padding: 0;
	}
	legend {
		font-weight: 600;
		margin-bottom: 4px;
	}
	.checks {
		display: flex;
		flex-wrap: wrap;
		gap: 8px 16px;
	}
	.check {
		display: inline-flex;
		align-items: center;
		gap: 6px;
		font-weight: 400;
		text-transform: capitalize;
	}
	.check input {
		width: 20px;
		min-height: 20px;
	}
	.play,
	.add {
		display: flex;
		gap: 8px;
		align-items: center;
		flex-wrap: wrap;
		margin-bottom: 10px;
	}
	.play strong {
		flex: 1 1 140px;
	}
	.play select {
		flex: 1 1 160px;
		width: auto;
	}
	.add select,
	.add input {
		flex: 1 1 200px;
		width: auto;
	}
	.media {
		display: grid;
		gap: 6px;
		justify-items: start;
		margin-bottom: 14px;
	}
	.savebar {
		position: sticky;
		bottom: 0;
		display: flex;
		align-items: center;
		gap: 12px;
		padding: 12px 0;
		background: var(--bg);
	}
	.ok {
		color: var(--ok);
		font-weight: 600;
	}
</style>
