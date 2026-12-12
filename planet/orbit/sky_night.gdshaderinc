// [sky] The night sky of planet/orbit/orbit_sky.gdshader: stars and the galaxy (fixed in space, turning
// with the suns) and the moon's disc. Included after the main shader's uniforms and noise helpers.
//
// How clear the air is decides how much of it shows ("seeing"): over the dusty planet of the first
// hours only the brightest stars get through and the galaxy is a rumour; as the planet is cleaned
// (clarity) and the dust settles (haze), the faint stars and the galaxy's band come out. The dome
// itself also deepens a little at night under clear air, so they stand out.

// The galaxy's plane (its normal) and the direction of its bright core, in the star frame.
const vec3 GALAXY_N = vec3(0.32, 0.78, -0.54);
const vec3 GALAXY_CORE = vec3(0.83, -0.05, 0.55);

// 0 (dusty, just landed) .. 1 (clean planet, clear air).
float night_seeing() {
	return clamp(0.75 * clarity + 0.3 * (1.0 - haze), 0.0, 1.0);
}

// One layer of stars on a lattice of cells `scale` per radian. Each picked cell holds one star at a
// jittered point; the sky's sphere slices the cell, so stars whose point lies off the slice show
// smaller and fainter (a natural spread of sizes). `sigma` is the star's radius in cells (kept
// inside its cell: no clipped half-stars). Returns the light added.
vec3 star_layer(vec3 sd, float scale, float density, float sigma, float bright_pow, float dark, float seeing, float tw_amt, float glow) {
	vec3 sp = sd * scale;
	vec3 cell = floor(sp);
	if (hash3(cell) > density) {
		return vec3(0.0);
	}
	vec3 jit = vec3(hash3(cell + 11.0), hash3(cell + 23.0), hash3(cell + 37.0)) - 0.5;
	vec3 p = cell + 0.5 + jit * 0.3;
	float r = length(sp - p);
	float b = pow(hash3(cell + 7.0), bright_pow);  // 0 faint .. 1 bright: most stars are faint
	// Dust hides the faint ones first; darkness shows the bright ones first (the blue hour).
	float limit = mix(0.55, 0.0, seeing);
	float show = smoothstep(limit, limit + 0.25, b + 0.08);
	float fade = smoothstep(mix(0.45, 0.0, b), mix(1.0, 0.35, b), dark);
	// Twinkle: only low in the sky, where the air is thick, slow and slight.
	float ph = hash3(cell + 53.0) * 6.2832;
	float tw = 1.0 + tw_amt * (0.6 * sin(cloud_t * (2.1 + 2.6 * hash3(cell + 61.0)) + ph) + 0.4 * sin(cloud_t * 5.3 + ph * 2.0));
	float core = exp(-r * r / (2.0 * sigma * sigma));
	float halo = glow * b * b * exp(-r * r / (2.0 * sigma * sigma * 4.0));
	// Colour temperature: mostly white, some warm, a few blue-white.
	float tsel = hash3(cell + 3.0);
	vec3 tint = tsel < 0.22 ? vec3(1.0, 0.82, 0.64) : (tsel > 0.8 ? vec3(0.74, 0.84, 1.0) : vec3(0.96, 0.95, 1.0));
	return tint * (core + halo) * mix(0.22, 2.4, b) * (1.0 + 2.2 * glow * b * b * b) * show * fade * tw;
}

// The galaxy: a soft band with a brighter core, clumpy star clouds and a dark dust rift down its
// middle. Cheap (3 value-noise taps). Returns its brightness (0..~1) at the star-frame direction `sd`.
float galaxy_band(vec3 sd, out float lane_out) {
	float n1 = vnoise(sd * 6.0 + vec3(3.1, 7.7, 1.3));
	float n2 = vnoise(sd * 17.0 + vec3(9.4, 2.2, 5.6));
	float n3 = vnoise(sd * 46.0 + vec3(1.9, 4.4, 8.2));
	// The band wanders a little off a great circle.
	float lat = dot(sd, GALAXY_N) + 0.03 * (n1 - 0.5);
	float wide = exp(-lat * lat / (2.0 * 0.17 * 0.17));
	float thin = exp(-lat * lat / (2.0 * 0.06 * 0.06));
	float bulge = pow(max(dot(sd, GALAXY_CORE), 0.0), 3.0);
	// Clumpy light: star clouds along the band, a fine grain of unresolved stars.
	float glow = (wide * 0.4 + thin * 0.6) * mix(0.45, 1.3, n1) * (0.5 + 1.0 * bulge);
	glow *= 0.75 + 0.5 * n3;
	// The rift: a long dark lane down the middle, its width and depth wandering, ragged edges.
	float w = 0.018 + 0.03 * n2;
	float off = 0.025 * (n1 - 0.5) - 0.01;
	float lane = exp(-pow((lat - off) / w, 2.0)) * smoothstep(0.25, 0.65, 0.55 * n2 + 0.45 * n1) * (0.75 + 0.25 * n3);
	lane_out = lane;
	glow *= 1.0 - 0.8 * lane;
	return glow;
}

// How deep into the night it is, 0 (day) .. 1 (full night): the suns' depth under the horizon (the
// bright stars come out in the blue hour, the faint ones and the galaxy only once it is dark).
// [sky] day_stars (data/globe_skies, Rime): a thin far atmosphere where the stars stay out by day.
uniform float day_stars = 0.0;

float night_depth() {
	float se = max(dot(sun1_dir, up_dir), dot(sun2_dir, up_dir));
	return max((1.0 - smoothstep(-0.2, 0.03, se)) * (1.0 - smoothstep(0.0, 0.6, day)), day_stars);
}

vec3 night_stars(vec3 col, vec3 d, float e, float clear_sky, bool cube) {
	float dark = night_depth();
	if (dark <= 0.0 || space > 0.5) {
		return col;
	}
	float seeing = night_seeing() * clear_sky;
	vec3 sd = star_dir(d);
	float hz = smoothstep(-0.01, 0.3, e);       // thick air near the horizon
	float ext = mix(0.25, 1.0, hz);              // extinction: fewer, dimmer stars low down
	float lane;
	float gal = galaxy_band(sd, lane);
	// Under clean air the night dome deepens toward the zenith (the stars stand out against it).
	col *= 1.0 - 0.16 * seeing * dark * smoothstep(0.1, 0.7, e);
	// The galaxy: barely there over the dust, a clear soft band over a clean planet.
	vec3 gal_col = mix(vec3(0.5, 0.58, 0.82), vec3(0.92, 0.84, 0.72), clamp(pow(max(dot(sd, GALAXY_CORE), 0.0), 2.0), 0.0, 1.0));
	float gal_amt = mix(0.025, 0.32, pow(seeing, 1.3)) * smoothstep(0.55, 1.0, dark) * hz * hz;
	if (cube) {
		// The radiance map gets only a breath of it (broad, no stars).
		return col + gal_col * gal * gal_amt * 0.3;
	}
	col += gal_col * gal * gal_amt;
	float tw_amt = 0.45 * (1.0 - smoothstep(0.04, 0.4, e));
	// Faint, numerous stars (denser along the galaxy, none in its dust lanes) and fewer bright ones.
	float dense = mix(0.05, 0.11, clamp(gal * 1.2, 0.0, 1.0)) * (1.0 - 0.7 * lane) * mix(0.35, 1.0, seeing);
	vec3 st = star_layer(sd, 150.0, dense, 0.16, 5.0, dark, seeing, tw_amt, 0.0);
	st += star_layer(sd, 62.0, 0.05, 0.05, 3.2, dark, max(seeing, 0.5), tw_amt, 0.45);
	// The moon's glare hides the stars round it.
	float glare = pow(max(dot(d, moon_dir), 0.0), 60.0) * smoothstep(-0.03, 0.05, dot(moon_dir, up_dir));
	col += st * ext * mix(vec3(1.0, 0.78, 0.6), vec3(1.0), hz) * clear_sky * mix(0.7, 1.0, seeing) * (1.0 - 0.85 * glare);
	return col;
}

// The moon's disc (call where orbit_sky.gdshader drew it): a soft-limbed full moon with broad grey
// seas, bright at night, a pale ghost by day. `md` is the disc mask (0..1), `cm` = dot(d, moon_dir).
vec3 moon_disc(vec3 col, vec3 d, float cm, float md, float vism, float clear_sky) {
	if (md <= 0.0) {
		return col;
	}
	// Disc-local coordinates (unit radius), fixed to the star frame so the seas keep their place.
	vec3 mn = star_dir(moon_dir);
	vec3 ax = normalize(cross(mn, vec3(0.0, 1.0, 0.0)));
	vec3 ay = cross(mn, ax);
	vec3 t = star_dir(d) - mn * cm;
	float rad = 0.0224;  // the disc's angular radius (matches the mask in orbit_sky.gdshader)
	vec2 q = vec2(dot(t, ax), dot(t, ay)) / rad;
	float rr = clamp(dot(q, q), 0.0, 1.0);
	float seas = vnoise(vec3(q * 1.9, 4.7)) * 0.65 + vnoise(vec3(q * 4.3, 9.1)) * 0.35;
	float albedo = mix(1.0, 0.66, smoothstep(0.36, 0.7, seas));
	float limb = mix(1.0, 0.82, rr * rr);  // a slight darkening to the edge: a ball, not a coin
	vec3 moon_n = moon_color * albedo * limb * 1.2;
	vec3 moon_d = col + moon_color * mix(0.06, 0.13, albedo) * limb;
	return mix(col, mix(moon_n, moon_d, day), md * vism * clear_sky);
}
