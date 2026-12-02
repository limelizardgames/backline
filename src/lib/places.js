// Cities we support for location search in Phase 1 (DFW), with approximate center points.
// Keeps us free of paid geocoding APIs; add cities as we expand.
/** @type {{ name: string, lat: number, lng: number }[]} */
export const CITIES = [
	{ name: 'Addison', lat: 32.9618, lng: -96.8292 },
	{ name: 'Allen', lat: 33.1032, lng: -96.6706 },
	{ name: 'Arlington', lat: 32.7357, lng: -97.1081 },
	{ name: 'Bedford', lat: 32.844, lng: -97.1431 },
	{ name: 'Carrollton', lat: 32.9537, lng: -96.8903 },
	{ name: 'Dallas', lat: 32.7767, lng: -96.797 },
	{ name: 'Denton', lat: 33.2148, lng: -97.1331 },
	{ name: 'Euless', lat: 32.8371, lng: -97.0820 },
	{ name: 'Fort Worth', lat: 32.7555, lng: -97.3308 },
	{ name: 'Frisco', lat: 33.1507, lng: -96.8236 },
	{ name: 'Garland', lat: 32.9126, lng: -96.6389 },
	{ name: 'Grand Prairie', lat: 32.746, lng: -96.9978 },
	{ name: 'Grapevine', lat: 32.9343, lng: -97.0781 },
	{ name: 'Irving', lat: 32.814, lng: -96.9489 },
	{ name: 'Keller', lat: 32.9346, lng: -97.2517 },
	{ name: 'Lewisville', lat: 33.0462, lng: -96.9942 },
	{ name: 'Mansfield', lat: 32.5632, lng: -97.1417 },
	{ name: 'McKinney', lat: 33.1972, lng: -96.6398 },
	{ name: 'Mesquite', lat: 32.7668, lng: -96.5992 },
	{ name: 'Plano', lat: 33.0198, lng: -96.6989 },
	{ name: 'Richardson', lat: 32.9483, lng: -96.7299 },
	{ name: 'Rockwall', lat: 32.9312, lng: -96.4597 },
	{ name: 'Weatherford', lat: 32.7593, lng: -97.7973 }
];

/** @param {string} name */
export function cityCoords(name) {
	return CITIES.find((c) => c.name === name) ?? null;
}
