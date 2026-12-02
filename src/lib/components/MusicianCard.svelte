<script>
	import { resolve } from '$app/paths';

	/** @type {{ p: any, instrumentName: Map<number, string>, genreName: Map<number, string>, distance?: number | null }} */
	let { p, instrumentName, genreName, distance = null } = $props();
</script>

<a class="card mcard" href={resolve(`musician/?id=${p.id}`)}>
	<div class="top">
		<h3>{p.display_name}</h3>
		<span class="muted small">
			{p.city || 'Location not set'}{#if distance != null}&nbsp;· {Math.round(distance)} mi{/if}
		</span>
	</div>
	{#if p.looking_for}<p class="looking">{p.looking_for}</p>{/if}
	<ul class="chips">
		{#each p.profile_instruments as pi (pi.instrument_id)}
			<li class="chip accent">{instrumentName.get(pi.instrument_id)} · {pi.skill}/5</li>
		{/each}
	</ul>
	<ul class="chips genres">
		{#each p.profile_genres.slice(0, 5) as g (g.genre_id)}
			<li class="chip">{genreName.get(g.genre_id)}</li>
		{/each}
	</ul>
</a>

<style>
	.mcard {
		display: grid;
		gap: 8px;
		color: inherit;
		text-decoration: none;
		align-content: start;
	}
	.mcard:hover {
		border-color: var(--accent);
	}
	.top {
		display: flex;
		justify-content: space-between;
		gap: 8px;
		align-items: baseline;
		flex-wrap: wrap;
	}
	h3 {
		margin: 0;
		font-size: 1.1rem;
	}
	.looking {
		margin: 0;
		font-weight: 600;
	}
</style>
