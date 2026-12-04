<script>
	// Star rating. Read-only when `value` is a number and no `name` is given; otherwise an accessible 1-5 picker.
	/** @type {{ value: number | null, name?: string, label?: string, required?: boolean }} */
	let { value = $bindable(), name, label = 'Rating', required = false } = $props();
</script>

{#if name}
	<fieldset class="pick">
		<legend>{label}</legend>
		<div class="row">
			{#each [1, 2, 3, 4, 5] as n (n)}
				<label class="star" class:on={(value ?? 0) >= n}>
					<input type="radio" {name} value={n} bind:group={value} {required} />
					<span aria-hidden="true">★</span>
					<span class="sr-only">{n} of 5</span>
				</label>
			{/each}
			{#if value && !required}
				<button type="button" class="clear small" onclick={() => (value = null)}>Clear</button>
			{/if}
		</div>
	</fieldset>
{:else if value != null}
	<span class="show" aria-label="{Number(value).toFixed(1)} out of 5">
		{#each [1, 2, 3, 4, 5] as n (n)}<span aria-hidden="true" class:on={Math.round(Number(value)) >= n}>★</span>{/each}
		<span class="num">{Number(value).toFixed(1)}</span>
	</span>
{/if}

<style>
	.pick {
		border: 0;
		padding: 0;
		margin: 0 0 12px;
	}
	legend {
		font-weight: 600;
		margin-bottom: 2px;
	}
	.row {
		display: flex;
		align-items: center;
		gap: 2px;
	}
	.star {
		display: inline-flex;
		align-items: center;
		justify-content: center;
		width: 40px;
		height: 40px;
		margin: 0;
		font-size: 1.6rem;
		color: var(--border);
		cursor: pointer;
	}
	.star input {
		position: absolute;
		opacity: 0;
		width: 1px;
		height: 1px;
	}
	.star.on {
		color: var(--accent);
	}
	.star:has(input:focus-visible) {
		outline: 3px solid var(--accent);
		border-radius: 6px;
	}
	.clear {
		background: none;
		border: 0;
		color: var(--muted);
		text-decoration: underline;
		cursor: pointer;
		min-height: 40px;
	}
	.show {
		color: var(--border);
		white-space: nowrap;
	}
	.show .on {
		color: var(--accent);
	}
	.num {
		color: var(--text);
		font-weight: 700;
		margin-left: 4px;
	}
</style>
