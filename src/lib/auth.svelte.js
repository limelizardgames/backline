import { supabase, configured } from './supabase.js';

/** Shared sign-in state for the whole app. */
export const auth = $state({
	/** @type {import('@supabase/supabase-js').User | null} */
	user: null,
	ready: false
});

let started = false;

export function startAuth() {
	if (started) return;
	started = true;
	if (!configured) {
		auth.ready = true;
		return;
	}
	supabase.auth
		.getSession()
		.then(({ data }) => {
			auth.user = data.session?.user ?? null;
		})
		.catch((e) => console.error('[Backline] sign-in check failed', e))
		.finally(() => {
			auth.ready = true;
		});
	supabase.auth.onAuthStateChange((_event, session) => {
		auth.user = session?.user ?? null;
		auth.ready = true;
	});
}

export async function signOut() {
	await supabase.auth.signOut();
}
