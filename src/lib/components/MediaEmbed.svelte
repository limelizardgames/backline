<script>
	import { toEmbed, safeLink } from '#lib/embeds.js';

	/** @type {{ link: string }} */
	let { link } = $props();
	const embed = $derived(toEmbed(link));
	const href = $derived(safeLink(link));
</script>

{#if embed}
	<iframe
		title="Music player"
		src={embed.src}
		height={embed.height}
		loading="lazy"
		allow="autoplay; encrypted-media; picture-in-picture"
		allowfullscreen
	></iframe>
{:else if href}
	<a {href} target="_blank" rel="noopener noreferrer nofollow">{new URL(href).hostname}</a>
{/if}

<style>
	iframe {
		width: 100%;
		border: 0;
		border-radius: 12px;
		background: var(--surface-2);
	}
</style>
