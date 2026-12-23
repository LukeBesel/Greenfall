// [sky] Rime's own sky features on the globe, called from planet_extras (sky_planets.gdshaderinc).
// Its uniforms all start rime_ and are set from data/globe_skies/rime.json; at their defaults the
// feature is off and costs one branch.
//
// Rime is the far ice world (2.7 AU): a thin, cold atmosphere over a deep blue-black day sky with a
// narrow pale band on the horizon, two small weak suns, stars that stay out at noon (day_stars, in
// sky_night.gdshaderinc), the ringed gas giant Vane, a 22-degree ice-crystal halo (and sundogs with
// the sun low), and green-violet aurora curtains at night. While Rime is dirty an ice fog greys the
// horizon, thickens the halo and dims the aurora; healed, the sky is deep and crisp.
//
// The thin air is Rime's own gradient: it replaces the dome painted before it (Verdance's blue and
// its warm sunsets), so the suns are drawn here too (small and crisp); the moon disc goes with it
// (Rime has no small moon: Vane is its moon). Clouds, stars and the ground come after, as on every
// planet. Everything is in the star frame (star_dir), so Vane turns with the stars and the suns.

uniform float rime_on = 0.0;
// The thin-air dome: zenith, the horizon band and its height (larger = narrower), by day and night.
uniform vec3 rime_zenith : source_color = vec3(0.02, 0.045, 0.12);
uniform vec3 rime_horizon : source_color = vec3(0.42, 0.6, 0.74);
uniform float rime_band = 9.0;
uniform vec3 rime_zenith_night : source_color = vec3(0.006, 0.01, 0.026);
uniform vec3 rime_horizon_night : source_color = vec3(0.035, 0.055, 0.1);
// Ice fog low over the horizon (a dirty planet; eases off with clarity in the data).
uniform vec3 rime_fog : source_color = vec3(0.55, 0.6, 0.65);
uniform float rime_fog_amt = 0.0;
// The thin air's low sun: a narrow gold-rose glow on the horizon toward the sun, cold above it.
uniform vec3 rime_low : source_color = vec3(1.0, 0.62, 0.42);
uniform vec3 rime_low_hi : source_color = vec3(0.62, 0.55, 0.72);
// The suns: small and crisp (radius in radians; the companion scales by sun2_size).
uniform float rime_sun_r = 0.0085;
// Vane: where it sits in the star frame (longitude from the primary, negative = trailing, rises
// after it; latitude), its size (sin of the angular radius), pole, rings and bands.
uniform float rime_giant_lon = -2.0;
uniform float rime_giant_lat = -0.3;
uniform float rime_giant_r = 0.11;
uniform vec3 rime_giant_pole = vec3(0.28, 0.94, 0.2);
uniform float rime_ring_in = 1.3;
uniform float rime_ring_out = 2.15;
uniform float rime_giant_fade = 0.16;
uniform vec3 rime_band_a : source_color = vec3(0.86, 0.78, 0.64);
uniform vec3 rime_band_b : source_color = vec3(0.52, 0.66, 0.68);
uniform vec3 rime_band_c : source_color = vec3(0.68, 0.56, 0.62);
// The 22-degree halo and sundogs (ice crystals in the air).
uniform float rime_halo = 0.0;
// Aurora curtains at night (strength; colours low and high).
uniform float rime_aurora = 0.0;
uniform vec3 rime_aurora_lo : source_color = vec3(0.22, 1.0, 0.62);
uniform vec3 rime_aurora_hi : source_color = vec3(0.5, 0.36, 1.0);

// Rime's gas giant and rings in the star frame. Returns the colour in front (premultiplied by
// `cover`, which is 1 on the planet and the ring's density on the rings).
vec3 rime_giant(vec3 sd, vec3 sun_s, float dayk, vec3 sky_c, out float cover) {
	cover = 0.0;
	vec3 gc = vec3(sin(rime_giant_lon) * cos(rime_giant_lat), sin(rime_giant_lat), cos(rime_giant_lon) * cos(rime_giant_lat));
	float gdot = dot(sd, gc);
	if (gdot < cos(asin(min(rime_giant_r * rime_ring_out, 0.95)) + 0.02)) {
		return vec3(0.0);
	}
	vec3 pole = normalize(rime_giant_pole);
	vec3 L = sun_s;
	vec3 front = vec3(0.0);
	float disc_ = gdot * gdot - (1.0 - rime_giant_r * rime_giant_r);
	bool on_planet = disc_ > 0.0;
	if (on_planet) {
		float t_planet = gdot - sqrt(disc_);
		vec3 n = normalize(sd * t_planet - gc);
		float lat = dot(n, pole);
		vec3 ex = normalize(cross(pole, vec3(0.0, 0.0, 1.0)));
		vec3 ey = cross(pole, ex);
		float lon = atan(dot(n, ey), dot(n, ex));
		// Banded clouds with a little turbulence, a pale storm oval.
		float turb = vnoise(vec3(lon * 2.0, lat * 14.0, 0.5)) * 0.65 + vnoise(vec3(lon * 4.1, lat * 29.0, 3.3)) * 0.35 - 0.5;
		float bands = lat * 9.0 + turb * 0.9 + sin(lat * 31.0 + turb * 3.0) * 0.12;
		float k1 = 0.5 + 0.5 * sin(bands * 3.1);
		float k2 = 0.5 + 0.5 * sin(bands * 1.3 + 1.7);
		vec3 alb = mix(mix(rime_band_a, rime_band_b, k1 * 0.7 + 0.15), rime_band_c, k2 * 0.35);
		alb *= 0.86 + 0.28 * vnoise(vec3(lon * 7.0, lat * 40.0, 7.7));
		vec2 so = vec2(lon - 0.6, (lat + 0.32) * 3.0);
		alb = mix(alb, vec3(0.95, 0.9, 0.82), smoothstep(0.32, 0.18, length(so)) * 0.6);
		float ndl = dot(n, L);
		float lit = smoothstep(-0.06, 0.32, ndl);
		float limb = pow(clamp(dot(n, -sd), 0.0, 1.0), 0.35);
		vec3 lc = alb * lit * limb * 0.72;
		lc += alb * vec3(0.5, 0.6, 0.8) * 0.035;  // the night side: faint ringshine
		// A thin bright atmosphere rim on the lit side.
		lc += vec3(0.7, 0.82, 1.0) * pow(1.0 - clamp(dot(n, -sd), 0.0, 1.0), 6.0) * smoothstep(-0.2, 0.4, ndl) * 0.35;
		front = lc;
		cover = 1.0;
	}
	// Rings: the giant is far away, so rays near it are taken as parallel (gnomonic offset v).
	float pg = dot(gc, pole);
	if (abs(pg) > 0.02) {
		vec3 v = sd / gdot - gc;
		float s = -dot(v, pole) / pg;
		vec3 toq = v + gc * s;
		float rr = length(toq) / rime_giant_r;
		if (rr > rime_ring_in && rr < rime_ring_out) {
			float u = (rr - rime_ring_in) / (rime_ring_out - rime_ring_in);
			float dens = 0.72 + 0.18 * sin(u * 37.0 + 0.6) + 0.1 * sin(u * 91.0);
			dens *= smoothstep(0.0, 0.04, u) * (1.0 - smoothstep(0.93, 1.0, u));
			dens *= 1.0 - smoothstep(0.52, 0.55, u) * (1.0 - smoothstep(0.57, 0.6, u)) * 0.92;  // the gap
			dens = clamp(dens * (0.6 + 0.4 * vnoise(vec3(u * 160.0, 0.5, 2.0))), 0.0, 1.0) * 0.85;
			// The planet's shadow across the rings (away from the suns).
			float along = dot(toq, L);
			float perp = length(toq - L * along);
			float inshadow = (1.0 - smoothstep(-0.05 * rime_giant_r, 0.0, along)) * (1.0 - smoothstep(rime_giant_r * 0.96, rime_giant_r * 1.04, perp));
			float shadow = 1.0 - 0.8 * inshadow;
			float ringlit = 0.35 + 0.65 * abs(dot(L, pole));
			vec3 rc = mix(vec3(0.82, 0.76, 0.66), vec3(0.62, 0.7, 0.74), u) * (0.85 * shadow * ringlit + 0.02);
			float vv = dot(v, v);
			float s_front = -sqrt(max(rime_giant_r * rime_giant_r - vv, 0.0));
			if (!(vv < rime_giant_r * rime_giant_r) || s < s_front) {
				front = mix(front, rc, dens);
				cover = max(cover, dens);
			}
		}
	}
	// Vane is far beyond the air: by day the thin blue lies over it a little.
	front = mix(front, sky_c, rime_giant_fade * (0.4 + 0.6 * dayk));
	return front * cover;
}

// Smooth noise along a circle of `n` cells: no seam behind the viewer.
float rime_ring_noise(float x, float n, float row) {
	float i = floor(x);
	float f = x - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash3(vec3(mod(i, n), row, 0.5)), hash3(vec3(mod(i + 1.0, n), row, 0.5)), f);
}

// The aurora: up to three tall curtains standing round the sky, each a wavy wall seen from below.
// `az` is the bearing from the pole, `e` the sine of the height. A wall is brighter where it turns
// edge-on (that is what draws the folds); rays stand in it and lean together overhead. The far
// curtain is there every clear night; the nearer two come in as rime_aurora climbs past 1.
// Every speed is a whole number of turns in cloud_t's wrap (10,752 s), so nothing ever jumps.
vec3 rime_curtains(float az, float e) {
	float w = still_night ? 0.0 : cloud_t * TAU / 10752.0;
	float up = max(e, 0.0) / sqrt(max(1.0 - e * e, 0.0025));  // tangent of the height
	float wide = smoothstep(0.9, 2.0, rime_aurora);
	float turn = az / TAU + 0.5;
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		float on = i == 0 ? 1.0 : smoothstep(0.25 * fi - 0.25, 0.25 * fi + 0.45, wide);
		if (on < 0.002) {
			continue;
		}
		// How far off the wall stands at this bearing (in heights of its hem), and its slope.
		float p1 = 2.0 * az + 31.0 * w + fi * 2.1;
		float p2 = 5.0 * az - 47.0 * w + fi * 4.3 + 0.9;
		float p3 = 13.0 * az + 71.0 * w + fi * 1.7 + 1.6 * sin(3.0 * az - 23.0 * w + fi);
		float wave = 0.24 * sin(p1) + 0.17 * sin(p2) + 0.055 * sin(p3);
		float slope = 0.48 * cos(p1) + 0.85 * cos(p2) + 0.72 * cos(p3);
		float dist = (i == 0 ? 9.5 : (i == 1 ? 3.6 : 1.5)) * (1.0 + wave);
		float alt = up * dist - 1.0;  // 0 at the hem
		if (alt < -0.35) {
			continue;
		}
		float fold = 0.55 + 0.75 * min(abs(slope), 1.6);
		// Rays: two sets drifting slowly through each other, finer in the far wall.
		float n1 = i == 0 ? 150.0 : 108.0;
		float n2 = i == 0 ? 330.0 : 290.0;
		float bend = wave * 5.0;
		float broad = rime_ring_noise(turn * 17.0 + bend * 0.3 + w / TAU * 17.0 * 9.0, 17.0, fi + 3.0);
		float r1 = rime_ring_noise(turn * n1 + bend - w / TAU * n1 * 7.0, n1, fi + 11.0);
		float r2 = rime_ring_noise(turn * n2 + bend * 2.0 + w / TAU * n2 * 5.0, n2, fi + 23.0);
		float ray = 0.16 + 1.1 * r1 * r1 + 0.9 * r2 * r1;
		ray = mix(ray, 0.8, smoothstep(0.75, 0.97, e));  // overhead they melt into one glow
		float tall = (i == 0 ? 2.6 : 1.3) * (0.55 + 0.9 * r1) * (0.7 + 0.6 * broad);
		float body = smoothstep(-0.16, 0.12, alt) * exp(-max(alt, 0.0) / tall);
		// Gaps: the curtain fades out and comes back along its length.
		float part = i == 0 ? smoothstep(0.05, 0.5, broad) : smoothstep(0.2, 0.7, broad);
		// A quiet night keeps to the pole; a strong one goes all the way round.
		float reach = mix(smoothstep(-0.45, 0.6, cos(az)), 1.0, wide * 0.75);
		vec3 c = mix(rime_aurora_lo, rime_aurora_hi, smoothstep(0.2, 1.5, alt / (0.6 + 0.5 * tall)));
		sum += c * body * ray * fold * part * reach * on * (i == 2 ? 0.45 : 0.8);
	}
	// The glow they leave in the thin air.
	float glow = exp(-abs(up - 0.22) * 3.2) * smoothstep(-0.7, 0.9, cos(az));
	sum += mix(rime_aurora_lo, rime_aurora_hi, 0.25) * glow * 0.1;
	return sum * smoothstep(-0.01, 0.05, e) * rime_aurora * 0.27;
}

vec3 rime_extras(vec3 col, vec3 d, float e, float c1, float s1e, inout float occl, bool cube) {
	if (rime_on < 0.5) {
		return col;
	}
	float h = clamp(e, 0.0, 1.0);
	float dayk = clamp(day, 0.0, 1.0);
	float s2e = dot(sun2_dir, up_dir);
	float lift = 1.0 + 0.7 * night_lift - 0.5 * night_dark;
	// --- The thin-air dome ---------------------------------------------------------------------
	vec3 day_c = mix(rime_horizon, rime_zenith, 1.0 - exp(-h * rime_band));
	vec3 night_c = mix(rime_horizon_night, rime_zenith_night, 1.0 - exp(-h * rime_band * 0.6)) * lift;
	// Where the view looks round the horizon: 1 toward the sun, 0 away from it.
	vec3 dh = d - up_dir * e;
	vec3 sh = sun1_dir - up_dir * s1e;
	float side = dot(dh, sh) / max(length(dh) * length(sh), 1e-4) * 0.5 + 0.5;
	// The low sun: a narrow gold-rose glow toward it (thin air: it does not climb the dome), a
	// faint violet earth-shadow band on the far side once it is down.
	float low = (1.0 - smoothstep(0.0, 0.32, abs(s1e))) * smoothstep(-0.18, 0.0, s1e);
	float glow = exp(-h * 15.0) * pow(side, 3.0) * low;
	vec3 lowc = mix(rime_low, rime_low_hi, smoothstep(0.0, 0.12, h));
	// Twilight: the dome dims slowly after sunset, the side of the sun keeping its glow.
	float tw = smoothstep(-0.2, 0.03, max(s1e, s2e - 0.04));
	vec3 rc = mix(night_c, day_c, max(dayk, tw * tw * 0.55));
	rc += lowc * glow * mix(0.9, 0.45, 1.0 - smoothstep(-0.15, 0.0, s1e)) * (0.4 + 0.6 * tw);
	float belt = (1.0 - side) * (1.0 - smoothstep(-0.02, 0.1, s1e)) * smoothstep(-0.2, -0.02, s1e);
	rc += rime_low_hi * 0.18 * belt * exp(-abs(h - 0.06) * 30.0);
	// Ice fog: a grey veil low down on a dirty planet (lit by day, a dim blue at night).
	rc = mix(rc, mix(rime_fog * 0.12 * lift, rime_fog, max(dayk, tw * 0.5)), rime_fog_amt * exp(-h * 7.0));
	// The horizon takes the depth fog's colour, so distant land melts into the thin air.
	rc = mix(rc, fog_col, 0.6 * (1.0 - smoothstep(0.0, 0.05 + 0.06 * rime_fog_amt, h)) * (1.0 - space));
	// Weather painted by the dome before (showers, storms) stays on.
	rc = mix(rc, vec3(0.56, 0.6, 0.66) * mix(0.25, 1.0, dayk), rain * 0.65);
	rc = mix(rc, dust * mix(0.25, 1.0, dayk), storm * 0.75);
	// --- The suns: small, crisp, a thin halo of their own ------------------------------------------
	float clear_k = 1.0 - storm * 0.8;
	if (!cube) {
		float a1 = 2.0 * asin(clamp(length(d - sun1_dir) * 0.5, 0.0, 1.0));
		float a2 = 2.0 * asin(clamp(length(d - sun2_dir) * 0.5, 0.0, 1.0));
		float r1 = rime_sun_r;
		float r2 = r1 * sun2_size;
		float vis1 = smoothstep(-0.02, 0.02, s1e);
		float vis2 = smoothstep(-0.02, 0.02, s2e);
		float path1 = smoothstep(-0.02, 0.25, s1e);
		vec3 ext1 = mix(vec3(1.0, 0.55, 0.3), vec3(1.0), path1);
		float disc1 = 1.0 - smoothstep(r1 * 0.85, r1, a1);
		float bloom1 = exp(-max(a1 - r1, 0.0) / (r1 * 0.5)) * 0.5 + exp(-a1 / 0.05) * 0.05 * (1.0 + rime_fog_amt);
		rc += sun1_color * ext1 * (disc1 * mix(6.0, 18.0, path1) + bloom1) * vis1 * clear_k;
		float disc2 = 1.0 - smoothstep(r2 * 0.85, r2, a2);
		float bloom2 = exp(-max(a2 - r2, 0.0) / (r2 * 0.45)) * 0.35;
		rc += sun2_color * (disc2 * 10.0 + bloom2) * sun2_strength * vis2 * clear_k;
	}
	// The dome above the horizon is Rime's (below it, the ground's bounce comes later).
	float above = smoothstep(-0.07, 0.0, e);
	col = mix(col, rc, above);
	// --- Vane ---------------------------------------------------------------------------------
	vec3 sd = star_dir(d);
	vec3 sun_s = star_dir(sun1_dir);
	float cover = 0.0;
	vec3 gfront = rime_giant(sd, sun_s, dayk, rc, cover);
	cover *= smoothstep(-0.01, 0.02, e);
	col = col * (1.0 - cover) + gfront * smoothstep(-0.01, 0.02, e);
	occl = max(occl, cover);
	// --- Aurora: curtains toward the pole, at night (in the air: in front of Vane) -------------
	float night_k = 1.0 - smoothstep(-0.16, 0.02, max(s1e, s2e));
	if (rime_aurora > 0.001 && night_k > 0.0 && e > -0.02 && space < 0.5) {
		vec3 nth = vec3(0.0, 1.0, 0.0) - up_dir * up_dir.y;
		float nl = length(nth);
		nth = nl > 1e-3 ? nth / nl : vec3(0.0, 0.0, 1.0);
		nth *= up_dir.y < 0.0 ? -1.0 : 1.0;  // the nearer pole
		float az = atan(dot(dh, cross(up_dir, nth)), dot(dh, nth));  // 0 toward the pole
		float fogged = 1.0 - 0.55 * rime_fog_amt;
		col += rime_curtains(az, e) * night_k * fogged * (cube ? 0.6 : 1.0);
	}
	// --- The 22-degree halo and sundogs (ice crystals in the air, in front of everything) -------
	if (rime_halo > 0.001 && !cube) {
		float a1 = 2.0 * asin(clamp(length(d - sun1_dir) * 0.5, 0.0, 1.0));
		float vis1 = smoothstep(-0.02, 0.04, s1e) * clear_k * (1.0 - rain * 0.8);
		float q1 = (a1 - 0.388) / 0.015;
		float q2 = (a1 - 0.40) / 0.05;
		float ring = exp(-q1 * q1) + 0.4 * exp(-q2 * q2) * step(0.384, a1);
		// Broken arcs, not a drawn ring: bright over the sun and at its sides, faint between and below.
		float qh = clamp((e - s1e) / 0.39, -1.0, 1.0);
		float arcs = 2.0 * qh * qh - 1.0;
		ring *= mix(0.22, 1.0, arcs * arcs) * mix(0.55, 1.0, smoothstep(-0.5, 0.3, qh));
		vec3 hc = mix(vec3(1.0, 0.84, 0.78), vec3(0.78, 0.88, 1.0), smoothstep(0.37, 0.4, a1));
		// Sundogs: bright where the ring meets the sun's height, with the sun low.
		float qe = (e - s1e) / 0.025;
		float qa = (a1 - 0.392) / 0.016;
		float dog = exp(-qe * qe) * exp(-qa * qa) * (1.0 - smoothstep(0.15, 0.55, s1e));
		col += hc * (ring * 0.6 + dog * 2.2) * rime_halo * vis1 * smoothstep(-0.02, 0.04, e);
	}
	return col;
}
