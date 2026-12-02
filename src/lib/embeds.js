// Turn a pasted music/video link into an embeddable player URL, when the site supports it.

/**
 * @param {string} link
 * @returns {{ kind: 'youtube' | 'spotify' | 'soundcloud', src: string, height: number } | null}
 */
export function toEmbed(link) {
	let u;
	try {
		u = new URL(link.trim());
	} catch {
		return null;
	}
	const host = u.hostname.replace(/^www\.|^m\./, '');

	if (host === 'youtube.com' || host === 'youtu.be' || host === 'music.youtube.com') {
		const id =
			host === 'youtu.be'
				? u.pathname.slice(1)
				: u.pathname.startsWith('/shorts/')
					? u.pathname.split('/')[2]
					: u.searchParams.get('v');
		if (id && /^[\w-]{6,20}$/.test(id))
			return { kind: 'youtube', src: `https://www.youtube-nocookie.com/embed/${id}`, height: 220 };
	}

	if (host === 'open.spotify.com') {
		const m = u.pathname.match(/^\/(?:intl-\w+\/)?(track|album|artist|playlist)\/(\w+)/);
		if (m)
			return {
				kind: 'spotify',
				src: `https://open.spotify.com/embed/${m[1]}/${m[2]}`,
				height: m[1] === 'track' ? 152 : 352
			};
	}

	if (host === 'soundcloud.com') {
		return {
			kind: 'soundcloud',
			src: `https://w.soundcloud.com/player/?url=${encodeURIComponent(u.href)}&color=%23f2a63b&visual=false`,
			height: 166
		};
	}

	return null;
}

/** Only allow http(s) links to be shown as plain links. @param {string} link */
export function safeLink(link) {
	try {
		const u = new URL(link.trim());
		return u.protocol === 'https:' || u.protocol === 'http:' ? u.href : null;
	} catch {
		return null;
	}
}
