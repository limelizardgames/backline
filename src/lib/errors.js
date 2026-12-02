/**
 * Turn a Supabase or network error into a message a person can act on.
 * The original error is also logged to the browser console for debugging.
 * @param {any} e
 */
export function friendlyError(e) {
	console.error('[Backline]', e);
	const msg = String(e?.message ?? e ?? 'Unknown error');
	if (/secret api key/i.test(msg))
		return `A secret Supabase key is being used in the browser. Swap SUPABASE_ANON_KEY for the publishable (anon) key and rotate the secret key. (${msg})`;
	if (/invalid api key|no api key|jwt|apikey/i.test(msg))
		return `Supabase rejected the API key. Check the SUPABASE_ANON_KEY variable. (${msg})`;
	if (/permission denied/i.test(msg))
		return `The database blocked this request. Run supabase/migrations/0003_grants.sql in the Supabase SQL editor. (${msg})`;
	if (/does not exist|could not find the (table|function)|schema cache/i.test(msg))
		return `The database is missing tables or functions. Run the SQL files in supabase/migrations. (${msg})`;
	if (/failed to fetch|networkerror|load failed/i.test(msg))
		return `Couldn't reach Supabase. Check the SUPABASE_URL variable. (${msg})`;
	return msg;
}

/**
 * Reject if a promise takes too long, so pages never sit on "Loading…" forever.
 * @template T
 * @param {PromiseLike<T>} p
 * @param {number} ms
 * @returns {Promise<T>}
 */
export function withTimeout(p, ms = 15000) {
	return Promise.race([
		Promise.resolve(p),
		new Promise((_, reject) =>
			setTimeout(() => reject(new Error('Failed to fetch: Supabase did not respond in time')), ms)
		)
	]);
}
