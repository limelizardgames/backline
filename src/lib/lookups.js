import { supabase } from './supabase.js';
import { withTimeout } from './errors.js';

/** @typedef {{ id: number, name: string, parent_id: number | null }} Genre */
/** @typedef {{ id: number, name: string }} Instrument */

/** @type {Promise<{ genres: Genre[], instruments: Instrument[] }> | null} */
let cache = null;

/** Genres and instruments rarely change, so load them once per visit. */
export function loadLookups() {
	cache ??= withTimeout(
		Promise.all([
			supabase.from('genres').select('id, name, parent_id').order('name'),
			supabase.from('instruments').select('id, name').order('name')
		])
	).then(([g, i]) => {
		if (g.error) throw g.error;
		if (i.error) throw i.error;
		return { genres: g.data, instruments: i.data };
	});
	// Don't keep a failed load around; try again next time.
	cache.catch(() => (cache = null));
	return cache;
}

/**
 * Genres grouped under their parent, for pickers.
 * @param {Genre[]} genres
 */
export function groupGenres(genres) {
	const parents = genres.filter((g) => g.parent_id === null);
	return parents.map((p) => ({
		parent: p,
		children: genres.filter((g) => g.parent_id === p.id)
	}));
}

export const AVAILABILITY = ['gigs', 'jams', 'recording', 'touring', 'lessons'];
export const SKILL_LABELS = ['', 'Beginner', 'Getting there', 'Solid', 'Advanced', 'Pro'];
