<script>
	import { friendlyError } from '#lib/errors.js';
	import { goto } from '$app/navigation';
	import { page } from '$app/state';
	import { resolve } from '$app/paths';
	import { supabase } from '#lib/supabase.js';
	import { auth } from '#lib/auth.svelte.js';

	const withId = $derived(page.url.searchParams.get('with'));

	/** @typedef {{ id: number, sender_id: string, recipient_id: string, body: string, created_at: string, read_at: string | null }} Msg */

	/** @type {Msg[]} */
	let all = $state([]);
	/** @type {Map<string, string>} */
	let names = $state(new Map());
	let draft = $state('');
	let sending = $state(false);
	let error = $state('');
	let loading = $state(true);
	/** @type {HTMLElement | undefined} */
	let threadEl = $state();

	$effect(() => {
		if (!auth.ready) return;
		if (!auth.user) {
			goto(resolve('/login'));
			return;
		}
		const uid = auth.user.id;
		load(uid);
		const channel = supabase
			.channel('inbox-' + uid)
			.on('postgres_changes', { event: 'INSERT', schema: 'public', table: 'messages' }, (payload) => {
				const m = /** @type {Msg} */ (payload.new);
				if ((m.sender_id === uid || m.recipient_id === uid) && !all.some((x) => x.id === m.id)) {
					all = [...all, m];
					fetchNames([m.sender_id, m.recipient_id]);
				}
			})
			.subscribe();
		return () => {
			supabase.removeChannel(channel);
		};
	});

	/** @param {string} uid */
	async function load(uid) {
		error = '';
		try {
			await loadData(uid);
		} catch (e) {
			error = friendlyError(e);
		} finally {
			loading = false;
		}
	}

	/** @param {string} uid */
	async function loadData(uid) {
		const { data, error: err } = await supabase
			.from('messages')
			.select('*')
			.or(`sender_id.eq.${uid},recipient_id.eq.${uid}`)
			.order('created_at', { ascending: true })
			.limit(1000);
		if (err) error = friendlyError(err);
		all = data ?? [];
		await fetchNames(all.flatMap((m) => [m.sender_id, m.recipient_id]).concat(withId ? [withId] : []));
		loading = false;
	}

	/** @param {string[]} ids */
	async function fetchNames(ids) {
		const missing = [...new Set(ids)].filter((i) => !names.has(i));
		if (!missing.length) return;
		const { data } = await supabase.from('profiles').select('id, display_name').in('id', missing);
		const next = new Map(names);
		for (const p of data ?? []) next.set(p.id, p.display_name || 'Musician');
		names = next;
	}

	const me = $derived(auth.user?.id ?? '');

	const conversations = $derived.by(() => {
		/** @type {Map<string, { other: string, last: Msg, unread: number }>} */
		const map = new Map();
		for (const m of all) {
			const other = m.sender_id === me ? m.recipient_id : m.sender_id;
			const c = map.get(other) ?? { other, last: m, unread: 0 };
			c.last = m;
			if (m.recipient_id === me && !m.read_at) c.unread++;
			map.set(other, c);
		}
		if (withId && !map.has(withId) && withId !== me)
			map.set(withId, { other: withId, last: /** @type {any} */ (null), unread: 0 });
		return [...map.values()].sort(
			(a, b) => (b.last?.created_at ?? '9').localeCompare(a.last?.created_at ?? '9')
		);
	});

	const thread = $derived(
		withId ? all.filter((m) => (m.sender_id === withId && m.recipient_id === me) || (m.sender_id === me && m.recipient_id === withId)) : []
	);

	// Mark incoming messages in the open conversation as read, and keep the view scrolled to the newest.
	$effect(() => {
		const unread = thread.filter((m) => m.recipient_id === me && !m.read_at).map((m) => m.id);
		if (unread.length) {
			const now = new Date().toISOString();
			supabase.from('messages').update({ read_at: now }).in('id', unread).then(() => {
				all = all.map((m) => (unread.includes(m.id) ? { ...m, read_at: now } : m));
			});
		}
		if (thread.length && threadEl) threadEl.scrollTop = threadEl.scrollHeight;
	});

	/** @param {SubmitEvent} e */
	async function send(e) {
		e.preventDefault();
		const body = draft.trim();
		if (!body || !withId) return;
		sending = true;
		error = '';
		const { data, error: err } = await supabase
			.from('messages')
			.insert({ sender_id: me, recipient_id: withId, body })
			.select()
			.single();
		sending = false;
		if (err) {
			error = err.message.includes('row-level security') ? "You can't message this person." : err.message;
			return;
		}
		draft = '';
		if (!all.some((x) => x.id === data.id)) all = [...all, data];
	}

	/** @param {string} iso */
	const when = (iso) =>
		new Date(iso).toLocaleString([], { month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit' });
</script>

<svelte:head><title>Messages · Backline</title></svelte:head>

<h1>Messages</h1>

{#if loading}
	<p class="muted">Loading…</p>
{:else}
	<div class="inbox" class:has-thread={!!withId}>
		<nav class="list card" aria-label="Conversations">
			{#if !conversations.length}
				<p class="muted small">
					No messages yet. Find someone on <a href={resolve('/musicians')}>Musicians</a> and say hi.
				</p>
			{/if}
			{#each conversations as c (c.other)}
				<a
					href={resolve(`messages/?with=${c.other}`)}
					aria-current={c.other === withId ? 'true' : undefined}
				>
					<span class="name">{names.get(c.other) ?? '…'}</span>
					{#if c.unread}<span class="badge">{c.unread}<span class="sr-only"> unread</span></span>{/if}
					{#if c.last}<span class="preview muted small">{c.last.body}</span>{/if}
				</a>
			{/each}
		</nav>

		{#if withId}
			<section class="thread card" aria-label="Conversation">
				<div class="thread-head">
					<a class="back" href={resolve('/messages')}>← All</a>
					<a href={resolve(`musician/?id=${withId}`)}><strong>{names.get(withId) ?? 'Musician'}</strong></a>
				</div>
				<div class="msgs" bind:this={threadEl} aria-live="polite">
					{#each thread as m (m.id)}
						<div class="msg" class:mine={m.sender_id === me}>
							<p>{m.body}</p>
							<time class="small" datetime={m.created_at}>{when(m.created_at)}</time>
						</div>
					{:else}
						<p class="muted small">Start the conversation.</p>
					{/each}
				</div>
				<form onsubmit={send}>
					<label class="sr-only" for="draft">Message</label>
					<textarea
						id="draft"
						rows="2"
						maxlength="4000"
						placeholder="Write a message"
						bind:value={draft}
						onkeydown={(e) => {
							if (e.key === 'Enter' && !e.shiftKey) {
								e.preventDefault();
								e.currentTarget.form?.requestSubmit();
							}
						}}
					></textarea>
					<button class="btn primary" disabled={sending || !draft.trim()}>Send</button>
				</form>
				{#if error}<p class="error small" role="alert">{error}</p>{/if}
			</section>
		{/if}
	</div>
{/if}

<style>
	.inbox {
		display: grid;
		gap: 16px;
		grid-template-columns: minmax(220px, 300px) 1fr;
		align-items: start;
	}
	.list {
		display: grid;
		gap: 2px;
		padding: 8px;
	}
	.list a {
		display: grid;
		grid-template-columns: 1fr auto;
		gap: 2px 8px;
		padding: 10px;
		border-radius: 8px;
		color: inherit;
		text-decoration: none;
	}
	.list a[aria-current='true'],
	.list a:hover {
		background: var(--surface-2);
	}
	.name {
		font-weight: 600;
	}
	.preview {
		grid-column: 1 / -1;
		white-space: nowrap;
		overflow: hidden;
		text-overflow: ellipsis;
	}
	.badge {
		background: var(--accent);
		color: var(--on-accent);
		border-radius: 999px;
		padding: 0 8px;
		font-size: 0.8rem;
		font-weight: 700;
	}
	.thread {
		display: flex;
		flex-direction: column;
		height: min(70vh, 640px);
		padding: 0;
	}
	.thread-head {
		display: flex;
		gap: 12px;
		align-items: center;
		padding: 12px 16px;
		border-bottom: 1px solid var(--border);
	}
	.back {
		display: none;
	}
	.msgs {
		flex: 1;
		overflow-y: auto;
		padding: 16px;
		display: flex;
		flex-direction: column;
		gap: 8px;
	}
	.msg {
		max-width: 80%;
		align-self: flex-start;
		background: var(--surface-2);
		padding: 8px 12px;
		border-radius: 14px 14px 14px 4px;
	}
	.msg.mine {
		align-self: flex-end;
		background: var(--accent-soft);
		border-radius: 14px 14px 4px 14px;
	}
	.msg p {
		margin: 0;
		white-space: pre-wrap;
		overflow-wrap: anywhere;
	}
	.msg time {
		color: var(--muted);
	}
	form {
		display: flex;
		gap: 8px;
		padding: 12px;
		border-top: 1px solid var(--border);
	}
	form textarea {
		min-height: 44px;
	}
	@media (max-width: 700px) {
		.inbox {
			grid-template-columns: 1fr;
		}
		.inbox.has-thread .list {
			display: none;
		}
		.back {
			display: inline;
		}
	}
</style>
