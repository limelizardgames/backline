import adapter from '@sveltejs/adapter-static';
import { sveltekit } from '@sveltejs/kit/vite';
import { defineConfig } from 'vite';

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
