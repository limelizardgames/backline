<script>
	// Placeholder for display ads or local sponsors. Renders nothing until an ad network is set up,
	// so pages stay clean. Never place this on messaging or profile-editing screens.
	/** @type {{ placement: string }} */
	let { placement } = $props();
	const enabled = import.meta.env.VITE_ADS_ENABLED === 'true';
</script>

{#if enabled}
	<aside class="ad" aria-label="Advertisement" data-placement={placement}>
		<span class="muted small">Sponsored</span>
	</aside>
{/if}

<style>
	.ad {
		margin: 24px 0;
		min-height: 90px;
		border: 1px dashed var(--border);
		border-radius: var(--radius);
		padding: 8px 12px;
	}
</style>
