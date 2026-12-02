<script>
	import { groupGenres } from '#lib/lookups.js';

	/** @type {{ genres: import('#lib/lookups.js').Genre[], selected: number[], max?: number }} */
	let { genres, selected = $bindable(), max = 8 } = $props();
	const groups = $derived(groupGenres(genres));
	let open = $state(/** @type {number | null} */ (null));

	/** @param {number} id */
	function toggle(id) {
		if (selected.includes(id)) selected = selected.filter((g) => g !== id);
		else if (selected.length < max) selected = [...selected, id];
	}
	const byId = $derived(new Map(genres.map((g) => [g.id, g.name])));
</script>

<div class="picker">
	{#if selected.length}
		<ul class="chips" aria-label="Selected genres">
			{#each selected as id (id)}
				<li>
					<button type="button" class="chip accent" onclick={() => toggle(id)}
						>{byId.get(id)} <span aria-hidden="true">×</span><span class="sr-only">remove</span></button
					>
				</li>
			{/each}
		</ul>
	{/if}
	<p class="muted small">Pick up to {max}. Choose a main genre or open it for more specific styles.</p>
	<div class="groups">
		{#each groups as g (g.parent.id)}
			<div class="group">
				<button
					type="button"
					class="chip"
					class:on={selected.includes(g.parent.id)}
					aria-pressed={selected.includes(g.parent.id)}
					onclick={() => toggle(g.parent.id)}>{g.parent.name}</button
				>
				{#if g.children.length}
					<button
						type="button"
						class="more"
						aria-expanded={open === g.parent.id}
						aria-label="More {g.parent.name} styles"
						onclick={() => (open = open === g.parent.id ? null : g.parent.id)}
						>{open === g.parent.id ? '−' : '+'}</button
					>
				{/if}
			</div>
		{/each}
	</div>
	{#if open !== null}
		{@const grp = groups.find((x) => x.parent.id === open)}
		{#if grp}
			<div class="children">
				{#each grp.children as c (c.id)}
					<button
						type="button"
						class="chip"
						class:on={selected.includes(c.id)}
						aria-pressed={selected.includes(c.id)}
						onclick={() => toggle(c.id)}>{c.name}</button
					>
				{/each}
			</div>
		{/if}
	{/if}
</div>

<style>
	button.chip {
		border: 1px solid var(--border);
		cursor: pointer;
		min-height: 36px;
		font: inherit;
		font-size: 0.9rem;
		color: var(--text);
	}
	button.chip.on {
		background: var(--accent);
		border-color: var(--accent);
		color: var(--on-accent);
	}
	.groups,
	.children {
		display: flex;
		flex-wrap: wrap;
		gap: 8px;
	}
	.children {
		margin-top: 10px;
		padding: 10px;
		border-radius: var(--radius);
		background: var(--surface-2);
	}
	.group {
		display: inline-flex;
		align-items: center;
		gap: 2px;
	}
	.more {
		min-width: 32px;
		min-height: 36px;
		border: 0;
		background: none;
		color: var(--muted);
		font-size: 1.1rem;
		cursor: pointer;
	}
	.chips {
		margin-bottom: 8px;
	}
</style>
