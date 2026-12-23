shader_type spatial;
// The globe is a distant backdrop. Keep the sun and its terminator, but
// don't project a recognisable shuttle silhouette across a continent.
render_mode shadows_disabled;

// Verdance from space (story cinematics). [space2] Read like a real planet from orbit: a few big
// continents with ragged, warped coasts in dark silty seas; dusty ochre and brown waste land with
// darker grey-brown sprawl (the dead cities and junk fields) along the coasts; slow soft cloud
// bands; a soft, warm terminator. Detail is band-limited by the pixel's footprint: the fine trash
// mottle only shows when the camera is close (it was a speckle at establishing scale).
// green = 0..1 tints the land back toward living green (finale/memories).
uniform float seed = 3.7;
uniform float green : hint_range(0.0, 1.0) = 0.0;
uniform float spin = 0.0;
uniform bool falling = false;
// Where the sea stops (0..1 of the height field): higher is more sea.
uniform float sea_level = 0.515;
varying vec3 lp;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i + vec3(0, 0, 0)), hash(i + vec3(1, 0, 0)), f.x),
				mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
				mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// fbm whose octaves fade to their mean once a cycle gets near a pixel (fw: the pixel's footprint
// in the same units as p). No speckle far away, full detail up close.
float fbm_aa(vec3 p, int oct, float fw) {
	float v = 0.0;
	float a = 0.5;
	float f = 1.0;
	for (int i = 0; i < oct; i++) {
		float k = 1.0 - smoothstep(0.25, 0.6, f * fw);
		v += a * mix(0.5, noise(p), k);
		p = p * 2.03 + vec3(1.7, 9.2, 3.1);
		a *= 0.5;
		f *= 2.03;
	}
	return v;
}

// The low pass, looking across Verdance's north cap. Piles of tipped
// panels with a dark underside, a lit face and a smaller piece on top.
// The cards are painted in surface space so they stay put under the pod.
vec3 salvage(vec3 base, vec2 p, float pixel, float layer) {
	vec2 cell = floor(p);
	float turn = hash(vec3(cell, layer));
	float size = hash(vec3(cell, layer + 5.0));
	float kind = hash(vec3(cell, layer + 9.0));
	vec2 axis = vec2(cos(turn * 3.14), sin(turn * 3.14));
	vec2 q = fract(p) - 0.5 - (vec2(kind, size) - 0.5) * 0.17;
	q = vec2(dot(q, axis), dot(q, vec2(-axis.y, axis.x)));
	// Bent edges, broken corners and crushed panels in the same pile.
	q.y += abs(q.x) * (turn - 0.5) * 0.55;
	vec2 half_span = vec2(0.18 + 0.16 * size, 0.065 + 0.15 * turn);
	vec2 d = abs(q) - half_span;
	float edge = max(d.x, d.y);
	edge = max(edge, (d.x + d.y + 0.15 * kind) * 0.707);
	float aa = max(0.026, pixel * 0.7);
	float shadow = 1.0 - smoothstep(-aa, aa, edge - 0.045);
	float face = 1.0 - smoothstep(-aa, aa, edge);
	vec3 metal = mix(vec3(0.065, 0.08, 0.095), vec3(0.47, 0.21, 0.095), smoothstep(0.25, 0.55, kind));
	metal = mix(metal, vec3(0.47, 0.45, 0.37), smoothstep(0.58, 0.94, kind));
	metal *= mix(0.65, 1.0, smoothstep(-0.11, 0.04, q.y));
	vec3 piece = mix(base * (1.0 - 0.35 * shadow), metal, face);
	return mix(base, piece, (1.0 - smoothstep(0.12, 0.36, pixel)) * 0.78);
}

void vertex() {
	lp = VERTEX;
}

void fragment() {
	vec3 n = normalize(lp);
	float c = cos(spin), s = sin(spin);
	n = vec3(c * n.x - s * n.z, n.y, s * n.x + c * n.z);
	// One pixel, in units of the unit sphere (grows toward the limb).
	float fw = max(length(fwidth(n)), 1e-5);

	// --- Continents: a low-frequency height field, domain-warped so coasts run in long arcs,
	// bays and capes instead of round blobs.
	vec3 q = n * 1.25 + seed;
	vec3 warp = vec3(noise(q), noise(q + 5.2), noise(q + 9.7)) - 0.5;
	warp += (vec3(noise(q * 2.3 + 3.1), noise(q * 2.3 + 7.4), noise(q * 2.3 + 1.9)) - 0.5) * 0.5;
	vec3 hp = n * 1.7 + warp * 1.1 + seed * 1.3;
	float h = fbm_aa(hp, 8, fw * 1.7);
	// Ragged coastlines: a little extra high-frequency bite right at sea level.
	float coastn = fbm_aa(n * 22.0 + seed * 2.0, 4, fw * 22.0) - 0.5;
	float hc = h + coastn * 0.035 * (1.0 - smoothstep(0.0, 0.06, abs(h - sea_level)));
	float aa = max(fwidth(hc) * 0.8, 0.0015);
	float land = smoothstep(sea_level - aa, sea_level + aa, hc);
	float elev = clamp((hc - sea_level) / 0.16, 0.0, 1.0);    // 0 at the coast .. 1 high inland
	float depth = clamp((sea_level - hc) / 0.08, 0.0, 1.0);   // 0 at the coast .. 1 deep sea

	// --- Land: dusty ochre plains, browner lowlands, pale high plateaus, worn mountain chains.
	float broad = fbm_aa(n * 4.0 + seed + 21.0, 4, fw * 4.0);
	float mid = fbm_aa(n * 14.0 + seed + 33.0, 5, fw * 14.0);
	float tex = fbm_aa(n * 46.0 + seed + 61.0, 4, fw * 46.0);
	vec3 ochre = vec3(0.45, 0.355, 0.25);
	vec3 umber = vec3(0.27, 0.215, 0.165);
	vec3 pale = vec3(0.56, 0.5, 0.42);
	vec3 rust = vec3(0.42, 0.26, 0.16);
	vec3 waste = mix(umber, ochre, smoothstep(0.38, 0.62, broad + (mid - 0.5) * 0.5));
	waste = mix(waste, pale, smoothstep(0.5, 1.0, elev) * 0.5);
	waste = mix(waste, rust, smoothstep(0.6, 0.72, broad + (mid - 0.5) * 0.5) * 0.3);
	// Old mountain chains: ridged noise along the warp, dark on one flank, light on the crest.
	float rg = 1.0 - abs(fbm_aa(n * 5.5 + warp * 1.6 + seed + 71.0, 5, fw * 5.5) * 2.0 - 1.0);
	float ridge = smoothstep(0.8, 0.96, rg) * smoothstep(0.1, 0.5, elev);
	waste = mix(waste, vec3(0.2, 0.165, 0.13), ridge * 0.55);
	waste *= mix(0.84, 1.1, tex) * mix(0.9, 1.06, mid);
	// Dead cities and junk fields: big grey-brown regions, mostly near the coasts and in the
	// lowlands, with a ragged edge.
	float coast = 1.0 - smoothstep(0.0, 0.4, elev);
	float sprawl_n = fbm_aa(n * 3.1 + seed + 47.0, 6, fw * 3.1) + (mid - 0.5) * 0.3;
	float sprawl = smoothstep(0.47, 0.56, sprawl_n + coast * 0.1 - elev * 0.06);
	vec3 junk = mix(vec3(0.13, 0.12, 0.11), vec3(0.25, 0.225, 0.2), smoothstep(0.3, 0.7, mid));
	junk *= mix(0.8, 1.15, tex);
	// Up close the junk fields break into the trash itself: bags, rust, bleached paper.
	float fine1 = fbm_aa(n * 110.0 + seed * 3.0, 4, fw * 110.0);
	float fine2 = fbm_aa(n * 300.0 + seed * 5.0, 3, fw * 300.0);
	junk = mix(junk, vec3(0.07, 0.065, 0.06), smoothstep(0.52, 0.7, fine1) * 0.6);
	junk = mix(junk, vec3(0.48, 0.3, 0.19), smoothstep(0.6, 0.74, fine2) * 0.35);
	junk = mix(junk, vec3(0.6, 0.57, 0.52), smoothstep(0.66, 0.8, fine2 + (fine1 - 0.5) * 0.4) * 0.3);
	waste = mix(waste, junk, sprawl);
	waste *= mix(0.9, 1.06, fine1);  // the same mottle, faint, over the open waste

	// --- Sea: dark slate water, silted brown-grey over the shelves and round the coasts.
	// Water from orbit is dark (albedo ~0.05): the land must read against it.
	vec3 deep = vec3(0.024, 0.031, 0.036);
	vec3 shelf = vec3(0.04, 0.043, 0.04);
	vec3 sea = mix(shelf, deep, smoothstep(0.0, 0.4, depth));
	sea = mix(sea, vec3(0.085, 0.072, 0.055), (1.0 - smoothstep(0.0, 0.1, depth)) * 0.5);
	// Silt plumes off the coasts, carried out along the currents.
	sea = mix(sea, vec3(0.07, 0.062, 0.05), (1.0 - smoothstep(0.0, 0.45, depth)) * smoothstep(0.45, 0.7, mid) * 0.4);
	sea *= mix(0.85, 1.12, broad);

	// --- Living (finale / memories): forest and grassland, deserts left on the high plateaus;
	// cleaner, bluer seas.
	vec3 living = mix(vec3(0.05, 0.12, 0.032), vec3(0.17, 0.24, 0.07), smoothstep(0.3, 0.7, broad));  // moss forest .. olive grass, never lime
	living = mix(living, vec3(0.42, 0.36, 0.25), smoothstep(0.6, 1.0, elev) * 0.45);
	living = mix(living, vec3(0.16, 0.17, 0.13), sprawl * 0.35);
	living *= mix(0.9, 1.08, mid);
	vec3 sea_g = mix(vec3(0.04, 0.085, 0.095), vec3(0.014, 0.035, 0.06), smoothstep(0.0, 0.4, depth));
	vec3 col = mix(mix(sea, sea_g, green), mix(waste, living, green), land);
	if (falling) {
		// Filled shoreline to shoreline. Overlapping layers on different
		// bearings break up the piles, dissolving before the horizon.
		vec2 yard = n.xz * 190.0 + warp.xz * 4.0;
		vec3 bank = mix(vec3(0.055, 0.054, 0.052), vec3(0.38, 0.27, 0.18), smoothstep(0.26, 0.7, fine1));
		bank = mix(bank, junk, 0.23);
		float cover = mix(0.4, 1.0, smoothstep(0.2, 0.65, fine1));
		bank = mix(bank, salvage(bank, yard, fw * 190.0, 3.0), cover * 0.7);
		yard = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * yard;
		bank = mix(bank, salvage(bank, yard * 1.83 + 0.6, fw * 348.0, 18.0), 0.6);
		col = mix(col, bank, (1.0 - green) * 0.89);
	}

	// --- Clouds: a few slow, soft bands (stretched along the lines of latitude) with a little
	// structure; sparse, so the land reads through.
	float drift = TIME * 0.0025 + spin * 0.3;
	vec3 cn = vec3(cos(drift) * n.x - sin(drift) * n.z, n.y, sin(drift) * n.x + cos(drift) * n.z);  // the air outruns the ground
	vec3 cp = cn * vec3(2.0, 10.0, 2.0) + vec3(0.0, noise(cn * 3.0 + 2.0) * 1.6, 0.0) + seed + 11.0;
	float band = fbm_aa(cp, 5, fw * 10.0);
	float puff = fbm_aa(cn * 9.0 + seed + 5.0, 4, fw * 9.0);
	// Fine streaks along the wind, so a band frays into wisps instead of a cotton ball.
	float wisp = fbm_aa(cn * vec3(6.0, 26.0, 6.0) + seed + 17.0, 3, fw * 26.0);
	// The air circulates in belts: cloudier latitudes, clearer ones between (soft, warped edges).
	float belt = 0.5 + 0.5 * cos(cn.y * 8.5 + (puff - 0.5) * 2.0 + 0.6);
	band += (belt - 0.5) * 0.14;
	float cl = smoothstep(0.51, 0.7, band + (puff - 0.5) * 0.3 + (wisp - 0.5) * 0.4);
	cl *= (0.5 + 0.5 * smoothstep(0.3, 0.75, puff)) * (0.55 + 0.45 * smoothstep(0.35, 0.65, wisp));
	// A thin dusty haze along the same bands, wider than the cloud itself: soft edges.
	float haze = smoothstep(0.45, 0.66, band + (wisp - 0.5) * 0.2) * 0.14;
	vec3 cloud = mix(vec3(0.6, 0.57, 0.52), vec3(0.86, 0.87, 0.86), green);
	col *= 1.0 - smoothstep(0.6, 0.8, band + 0.03) * 0.2 * (1.0 - cl);  // a faint shade round each band
	col = mix(col, cloud * 0.85, haze);
	col = mix(col, cloud, cl * 0.55);

	// --- Dust in the air: a thin veil over the whole disc, thicker toward the limb.
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float limb = pow(1.0 - ndv, 3.5);
	vec3 dust = mix(vec3(0.6, 0.5, 0.4), vec3(0.62, 0.72, 0.82), green);
	col = mix(col, dust, 0.045 + limb * 0.2);

	ALBEDO = col;
	// The sea is the only smooth surface (see light()); land and cloud stay matte.
	ROUGHNESS = mix(0.55, 0.97, max(land, cl));
	SPECULAR = 0.0;
}

// [space2] A soft terminator: sunlight wraps a little past the edge of day and reddens there
// (it crosses more dusty air), and the sea gives a broad, dim sun glint (a sharp one blew out).
void light() {
	float nl = dot(NORMAL, LIGHT);
	float wrap = 0.1;
	float d = clamp((nl + wrap) / (1.0 + wrap), 0.0, 1.0);
	d = d * d * (3.0 - 2.0 * d) * 0.35 + d * 0.65;
	vec3 tint = mix(vec3(1.0, 0.56, 0.34), vec3(1.0), smoothstep(-0.05, 0.4, nl));
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * d * tint / PI;
	float sea = 1.0 - smoothstep(0.6, 0.9, ROUGHNESS);
	if (sea > 0.0) {
		vec3 hv = normalize(VIEW + LIGHT);
		// One small, faint lobe: a broad one washed the lit sea out to a pale haze, and a
		// brighter one read as a blurry white blob.
		float g = pow(clamp(dot(NORMAL, hv), 0.0, 1.0), 160.0) * 0.008;
		SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * g * sea * clamp(nl, 0.0, 1.0) * vec3(1.0, 0.86, 0.7);
	}
}
