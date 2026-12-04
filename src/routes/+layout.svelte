<script>
	import '../app.css';
	import { asset, resolve } from '$app/paths';
	import { page } from '$app/state';
	import { auth, startAuth, signOut } from '#lib/auth.svelte.js';
	import { configured } from '#lib/supabase.js';

	/** @type {{children: import('svelte').Snippet}} */
	let { children } = $props();

	startAuth();

	let menuOpen = $state(false);

	const links = [
		{ href: resolve('/musicians'), label: 'Musicians' },
		{ href: resolve('/venues'), label: 'Venues' },
		{ href: resolve('/gigs'), label: 'Gigs' }
	];

	/** @param {string} href */
	const current = (href) => page.url.pathname.startsWith(href);

	$effect(() => {
		page.url.pathname;
		menuOpen = false;
	});
</script>

<svelte:head>
	<link rel="icon" href={asset('favicon.svg')} />
	<title>Backline</title>
	<meta name="description" content="Find bandmates and venues that fit your sound. Free for musicians." />
</svelte:head>

<a class="sr-only" href="#main">Skip to content</a>

<header>
	<nav class="container" aria-label="Main">
		<a class="brand" href={resolve('/')}>
			<img src={asset('favicon.svg')} alt="" width="28" height="28" />
			Backline
		</a>
		<button
			class="menu-toggle btn"
			aria-expanded={menuOpen}
			aria-controls="nav-links"
			onclick={() => (menuOpen = !menuOpen)}>Menu</button
		>
		<ul id="nav-links" class:open={menuOpen}>
			{#each links as l (l.href)}
				<li><a href={l.href} aria-current={current(l.href) ? 'page' : undefined}>{l.label}</a></li>
			{/each}
			{#if auth.user}
				<li>
					<a href={resolve('/messages')} aria-current={current(resolve('/messages')) ? 'page' : undefined}
						>Messages</a
					>
				</li>
				<li>
					<a href={resolve('/profile')} aria-current={current(resolve('/profile')) ? 'page' : undefined}
						>My profile</a
					>
				</li>
				<li><button class="linklike" onclick={signOut}>Sign out</button></li>
			{:else if auth.ready}
				<li><a class="btn primary" href={resolve('/login')}>Sign in</a></li>
			{/if}
		</ul>
	</nav>
</header>

<main id="main" class="container">
	{#if !configured}
		<p class="notice">
			Supabase isn't connected yet. Copy <code>.env.example</code> to <code>.env</code> and add your
			project's URL and anon key.
		</p>
	{/if}
	{@render children()}
</main>

<footer class="container muted small">
	<p>Backline is free for musicians. Always.</p>
</footer>

<style>
	header {
		background: var(--surface);
		border-bottom: 1px solid var(--border);
		position: sticky;
		top: 0;
		z-index: 10;
	}
	nav {
		display: flex;
		align-items: center;
		justify-content: space-between;
		gap: 12px;
		min-height: 60px;
		flex-wrap: wrap;
	}
	.brand {
		display: flex;
		align-items: center;
		gap: 8px;
		font-weight: 800;
		font-size: 1.2rem;
		color: var(--text);
		text-decoration: none;
	}
	ul {
		display: flex;
		align-items: center;
		gap: 4px;
		list-style: none;
		margin: 0;
		padding: 0;
	}
	ul a:not(.btn),
	.linklike {
		display: inline-flex;
		align-items: center;
		min-height: 44px;
		padding: 0 12px;
		border-radius: 8px;
		color: var(--text);
		text-decoration: none;
		font-weight: 600;
	}
	ul a[aria-current='page'] {
		background: var(--accent-soft);
	}
	.linklike {
		background: none;
		border: 0;
		font: inherit;
		font-weight: 600;
		cursor: pointer;
	}
	.menu-toggle {
		display: none;
	}
	main {
		padding-top: 24px;
		padding-bottom: 48px;
		min-height: 70vh;
	}
	footer {
		border-top: 1px solid var(--border);
		padding-top: 8px;
	}
	@media (max-width: 640px) {
		.menu-toggle {
			display: inline-flex;
		}
		ul {
			display: none;
			width: 100%;
			flex-direction: column;
			align-items: stretch;
			padding-bottom: 12px;
		}
		ul.open {
			display: flex;
		}
	}
</style>
