<script>
	import { resolve } from '$app/paths';
	import { auth } from '#lib/auth.svelte.js';
</script>

<svelte:head><title>Backline: find your band and your stage</title></svelte:head>

<section class="hero">
	<h1>Find your band.<br />Find your stage.</h1>
	<p class="lead">
		Show what you play, connect with musicians nearby, and find venues that actually book your kind
		of music. Free for musicians, including messaging.
	</p>
	<div class="cta">
		{#if auth.user}
			<a class="btn primary" href={resolve('/venues')}>See venues that fit you</a>
			<a class="btn" href={resolve('/profile')}>Edit my profile</a>
		{:else}
			<a class="btn primary" href={resolve('/login')}>Create your free profile</a>
			<a class="btn" href={resolve('/musicians')}>Browse musicians</a>
		{/if}
	</div>
	<p class="muted small">Now live in Dallas-Fort Worth.</p>
</section>

<section class="grid how">
	<div class="card">
		<h2>Show your skills</h2>
		<p>List your instruments and skill level, your genres, and add clips from YouTube, Spotify or SoundCloud.</p>
	</div>
	<div class="card">
		<h2>Find bandmates</h2>
		<p>Search by instrument, genre and distance. Message anyone for free, with no paywall.</p>
	</div>
	<div class="card">
		<h2>Find venues that fit</h2>
		<p>Every venue is matched to your genres and location, and each match tells you why it fits.</p>
	</div>
</section>

<style>
	.hero {
		padding: 32px 0 40px;
		max-width: 640px;
	}
	.hero h1 {
		font-size: clamp(2rem, 7vw, 3.2rem);
	}
	.lead {
		font-size: 1.15rem;
	}
	.cta {
		display: flex;
		flex-wrap: wrap;
		gap: 10px;
		margin: 20px 0 12px;
	}
	.how h2 {
		font-size: 1.15rem;
	}
</style>
