import adapter from '@sveltejs/adapter-static';
import { sveltekit } from '@sveltejs/kit/vite';
import { defineConfig } from 'vite';

// Stop the build if a secret Supabase key was pasted where the public one belongs.
// Secret keys must never ship to the browser; anyone could read them.
const key = process.env.VITE_SUPABASE_ANON_KEY ?? '';
const jwtRole = (() => {
	try {
		return JSON.parse(Buffer.from(key.split('.')[1], 'base64url').toString()).role;
	} catch {
		return null;
	}
})();
if (key.startsWith('sb_secret_') || jwtRole === 'service_role') {
	throw new Error(
		'SUPABASE_ANON_KEY is a SECRET key. Use the publishable (sb_publishable_...) or anon key from Supabase > Project Settings > API Keys, and rotate the secret key.'
	);
}

export default defineConfig({
	plugins: [
		sveltekit({
			compilerOptions: {
				// Force runes mode for the project, except for libraries. Can be removed in svelte 6.
				runes: ({ filename }) =>
					filename.split(/[/\\]/).includes('node_modules') ? undefined : true
			},

			// Static build for GitHub Pages. 404.html is the single-page-app fallback,
			// which GitHub Pages serves for any path it doesn't have a file for.
			adapter: adapter({ fallback: '404.html' }),

			// On GitHub Pages without a custom domain the site lives at /<repo-name>.
			// The deploy workflow sets BASE_PATH; leave it empty for a custom domain or local dev.
			paths: { base: process.env.BASE_PATH ?? '' }
		})
	]
});
