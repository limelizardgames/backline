import { supabase } from './supabase.js';

export const GIG_SELECT =
	'id, title, gig_date, start_time, set_length_min, pay_notes, description, status, boosted_until, venue_id, gig_genres(genre_id), venues(id, name, city, venue_type)';

/** Today's date in the viewer's time zone, as YYYY-MM-DD. */
export function today() {
	const d = new Date();
	return new Date(d.getTime() - d.getTimezoneOffset() * 60000).toISOString().slice(0, 10);
}

/** @param {string} ymd */
export function formatGigDate(ymd) {
	const [y, m, d] = ymd.split('-').map(Number);
	return new Date(y, m - 1, d).toLocaleDateString([], { weekday: 'short', month: 'short', day: 'numeric' });
}

/** @param {{ boosted_until: string | null }} g */
export const isBoosted = (g) => !!g.boosted_until && new Date(g.boosted_until) > new Date();

/** @param {{ featured_until?: string | null }} v */
export const isFeatured = (v) => !!v.featured_until && new Date(v.featured_until) > new Date();

/**
 * The signed-in musician's applications, keyed by gig id.
 * @param {string} uid
 */
export async function myApplications(uid) {
	const { data, error } = await supabase
		.from('gig_applications')
		.select('id, gig_id, status, note, created_at')
		.eq('applicant_id', uid);
	if (error) throw error;
	return new Map(data.map((a) => [a.gig_id, a]));
}
