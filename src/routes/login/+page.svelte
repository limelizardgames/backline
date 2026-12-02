<script>
	import { goto } from '$app/navigation';
	import { resolve } from '$app/paths';
	import { supabase } from '#lib/supabase.js';
	import { auth } from '#lib/auth.svelte.js';

	let email = $state('');
	let sent = $state(false);
	let busy = $state(false);
	let error = $state('');

	const redirectTo = () => window.location.origin + resolve('/profile');

	$effect(() => {
		if (auth.user) goto(resolve('/profile'));
	});

	/** @param {SubmitEvent} e */
	async function sendLink(e) {
		e.preventDefault();
		busy = true;
		error = '';
		const { error: err } = await supabase.auth.signInWithOtp({
			email,
			options: { emailRedirectTo: redirectTo() }
		});
		busy = false;
		if (err) error = err.message;
		else sent = true;
	}

	async function google() {
		const { error: err } = await supabase.auth.signInWithOAuth({
			provider: 'google',
			options: { redirectTo: redirectTo() }
		});
		if (err) error = err.message;
	}
</script>

<svelte:head><title>Sign in · Backline</title></svelte:head>

<div class="card narrow">
	<h1>Sign in or join</h1>
	<p class="muted">No password needed. We'll email you a sign-in link.</p>

	{#if sent}
		<p class="notice">Check <strong>{email}</strong> for your sign-in link.</p>
	{:else}
		<form onsubmit={sendLink}>
			<div class="field">
				<label for="email">Email</label>
				<input id="email" type="email" autocomplete="email" required bind:value={email} />
			</div>
			<button class="btn primary wide" disabled={busy}>{busy ? 'Sending…' : 'Email me a link'}</button>
		</form>
		<p class="or muted small">or</p>
		<button class="btn wide" onclick={google}>Continue with Google</button>
	{/if}
	{#if error}<p class="error" role="alert">{error}</p>{/if}
</div>

<style>
	.narrow {
		max-width: 420px;
		margin: 24px auto;
	}
	.wide {
		width: 100%;
	}
	.or {
		text-align: center;
		margin: 12px 0;
	}
</style>
