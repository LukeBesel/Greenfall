// [sky] The clouds of planet/orbit/orbit_sky.gdshader, anchored to the planet: a broken cumulus deck
// 700 m up and a thin cirrus veil 3.4 km up. Included after the main shader's uniforms and noise helpers.
// - Lit by the sun: one extra look along the deck toward the light shades each cloud, so it has a
//   bright side facing the sun, soft blue-grey shade and darker, denser bases seen from below.
// - Dawn and dusk: the deck goes gold, then (the sun just under the horizon still reaches 700 m) the
//   undersides keep a pink-orange afterglow while the sky darkens; the high cirrus keeps it longest.
// - Night: moonlit, a little lighter than the sky on the moon's side, darker bases; no grey smear.
// - Dust and clarity: over a dusty planet the clouds are tan-grey and soft; as the whole planet is
//   cleaned (clarity) they turn crisp bright white with clean edges and the cirrus shows.
// Cost per pixel: about three fbm (deck 4 + detail 2 + light 2, cirrus 4 value-noise taps).

// Verdance's broken banks catch the low light. Keep the same weather clock and
// sample count as the inland deck. Other planets retain their own cloud profile.
uniform float coastal_clouds = 0.0;

// Where a view ray from the eye leaves a shell of radius r round the planet's centre (-1: misses).
float cloud_shell_t(vec3 d, float r) {
	float b = dot(eye_pos, d);
	float c = dot(eye_pos, eye_pos) - r * r;
	float disc = b * b - c;
	if (disc <= 0.0) {
		return -1.0;
	}
	return -b + sqrt(disc);
}

// The deck's two coarse octaves (the first two of fbm), used to look along the deck toward the light.
float cloud_coarse(vec3 q) {
	return 0.5 * vnoise(q) + 0.25 * vnoise(q * 2.03 + vec3(1.7, 9.2, 3.1));
}

vec3 cloud_deck(vec3 col, vec3 d, float e, float c1, float cm, float vism, float vis1, float low1, float lift) {
	if (space > 0.5 || e < -0.02) {
		return col;
	}
	float s1e = dot(sun1_dir, up_dir);
	// How dingy the air makes the clouds: the start town's dust, and the planet still mostly dirty.
	float dingy = clamp(0.55 * haze + 0.45 * (1.0 - clarity), 0.0, 1.0);
	// Sunlight on the clouds: they stand high, so it lingers after sunset. Gold when low, then pink.
	float sun_on = smoothstep(-0.12, 0.03, s1e);
	vec3 glow_col = mix(vec3(1.0, 0.5, 0.56), vec3(1.0, 0.6, 0.32), smoothstep(-0.07, 0.02, s1e));
	// (The gold lasts the whole golden hour, as in Lucas's target: warm white only above ~30 degrees.)
	vec3 sun_c = mix(glow_col, vec3(1.0, 0.8, 0.52), smoothstep(0.02, 0.12, s1e));
	sun_c = mix(sun_c, vec3(1.0, 0.975, 0.94), smoothstep(0.14, 0.5, s1e));
	sun_c = mix(sun_c, sun_c * vec3(0.95, 0.9, 0.8), dingy * 0.6);
	// After sunset: how strong the afterglow is (none by day, none once the sun is well down).
	float after = smoothstep(-0.13, -0.02, s1e) * (1.0 - smoothstep(0.0, 0.1, s1e));
	vec3 sh = sun1_dir - up_dir * s1e;
	float toward = 0.5 + 0.5 * dot(normalize(d - up_dir * e + vec3(1e-4)), normalize(sh + vec3(1e-4)));
	float storm_k = clamp(storm, 0.0, 1.0);
	vec3 wind = vec3(cloud_t * 3.0, cloud_t * 0.35, cloud_t * 1.4);

	// --- Cirrus: a faint veil of combed streaks far above the deck.
	float cir_amt = mix(0.22, 0.85, clarity) * (1.0 - 0.45 * haze) * (1.0 - storm_k) * (1.0 - 0.75 * rain);
	if (cir_amt > 0.01) {
		float tc = cloud_shell_t(d, planet_r + 3400.0);
		if (tc > 0.0) {
			vec3 hc = eye_pos + d * tc + wind * 2.2;
			vec3 q = hc * vec3(1.0 / 2600.0, 1.0 / 420.0, 1.0 / 420.0);  // combed along the wind (world x)
			float n = vnoise(q) * 0.6 + vnoise(q * vec3(2.2, 3.4, 3.4) + vec3(4.1, 1.3, 7.7)) * 0.3
				+ vnoise(q * vec3(4.0, 11.0, 11.0) + vec3(2.9, 6.1, 0.4)) * 0.1;
			float veil = vnoise(hc / 3100.0 + vec3(8.3, 2.2, 5.5));
			float a_c = smoothstep(0.5, 0.82, n) * smoothstep(0.42, 0.72, veil) * cir_amt * 0.42;
			a_c *= smoothstep(0.0, 0.16, e) * (1.0 - 0.8 * smoothstep(3500.0, 11000.0, tc));
			float sun_on_c = smoothstep(-0.17, 0.03, s1e);
			vec3 cir_glow = mix(vec3(0.96, 0.44, 0.5), vec3(1.0, 0.6, 0.34), smoothstep(-0.1, 0.02, s1e));
			vec3 cir_day = mix(cir_glow, vec3(1.0, 0.99, 0.98), smoothstep(0.05, 0.3, s1e));
			vec3 cir_c = mix(col * 1.08 + moon_color * 0.02 * vism, cir_day * mix(0.55, 1.0, smoothstep(-0.05, 0.1, s1e)), sun_on_c);
			cir_c = mix(cir_c, col, 0.25 + 0.35 * haze);  // thin: the sky shows through
			col = mix(col, cir_c, a_c);
		}
	}

	// --- The deck.
	if (clouds <= 0.01) {
		return col;
	}
	float t = cloud_shell_t(d, planet_r + 700.0);
	if (t < 0.0) {
		return col;
	}
	vec3 hit = eye_pos + d * t;
	vec3 q0 = (hit + wind) / 520.0;
	vec3 q1 = q0 * 2.03 + vec3(1.7, 9.2, 3.1);
	vec3 q2 = q1 * 2.03 + vec3(1.7, 9.2, 3.1);
	vec3 q3 = q2 * 2.03 + vec3(1.7, 9.2, 3.1);
	float coarse = 0.5 * vnoise(q0) + 0.25 * vnoise(q1);
	float n = coarse + 0.125 * vnoise(q2) + 0.0625 * vnoise(q3);
	// Broken edges and small cloudlets: crisp over a clean planet, smudged in dusty air.
	float coast = coastal_clouds * (1.0 - rain) * (1.0 - storm_k);
	float crisp = mix(1.3, 0.55 + 0.32 * coast, dingy);
	vec3 qd = (hit + wind * 1.3) / 130.0;
	float puff = vnoise(qd);
	n += ((puff - 0.5) * 0.16 + (vnoise((hit + wind * 1.6) / 47.0) - 0.5) * 0.07) * crisp;
	// Break up the initial clear sky but leave both ends of the forecast alone.
	// The 0.35 starting cover on dusty Verdance otherwise exposes only the very
	// highest peaks of the noise, without enough cloud body to cast soft shade.
	float cover = mix(0.72, 0.38, clouds) - coast * clouds * (1.0 - clouds) * 0.28;
	cover = mix(cover, 0.2, rain);
	float soft = mix(0.045, 0.15 - 0.056 * coast, dingy);
	float a = smoothstep(cover, cover + soft, n);
	if (a <= 0.001) {
		return col;
	}
	a *= smoothstep(-0.02, 0.12, e) * (1.0 - smoothstep(1800.0, 5200.0, t) * 0.7);
	float thick = smoothstep(cover + 0.03, cover + 0.24, n);
	// The light (the sun, or the moon at night) seen along the deck: where the cloud thins toward it,
	// that side faces it and is lit; where more cloud stands between, it is in its own shade.
	vec3 up_h = normalize(hit);
	vec3 ldir = s1e > -0.14 ? sun1_dir : moon_dir;
	vec3 lt = ldir - up_h * dot(ldir, up_h);  // shrinks as the light climbs (lit from above: bases shade)
	float c_l = cloud_coarse(q0 + lt * (260.0 / 520.0));
	float puff_l = vnoise(qd + lt * (50.0 / 130.0));  // each lobe's own lit side
	float facing = clamp(0.6 + (coarse - c_l) * 6.5 + (puff - puff_l) * 1.1 * crisp, 0.0, 1.0);
	float light = facing * mix(1.0, 0.32, thick) + (1.0 - thick) * 0.3;
	// Looking up, the flat underside shows (grey); toward the horizon the sunlit sides and tops do.
	light *= 1.0 - 0.3 * thick * smoothstep(0.08, 0.6, e) * smoothstep(0.1, 0.4, s1e);
	light = clamp(light, 0.0, 1.0);

	// Day: blue-grey shade (tan-grey in dust), the sunlit side warm white, gold and pink when low.
	float low = 1.0 - smoothstep(0.05, 0.35, s1e);
	vec3 shade = mix(vec3(0.5, 0.56, 0.67), vec3(0.62, 0.57, 0.5), dingy);
	shade = mix(shade, vec3(0.46, 0.44, 0.56), low * 0.7);
	// The cool undersides pick up the surrounding sky, excluding the HDR sun
	// disc. Reserve the warmest colour for a thin edge facing the sun.
	shade = mix(shade, vec3(0.36, 0.41, 0.52), coast * low * thick * 0.55);
	shade = mix(shade, mix(col, min(col, vec3(1.0)), coast), 0.12);
	vec3 day_cc = mix(shade, sun_c * mix(1.08, 0.95, dingy), light * sun_on);
	// Undersides catch the low sun and keep its afterglow: strongest toward the sun.
	day_cc = mix(day_cc, glow_col * 0.95, after * thick * mix(0.35, 0.8, toward) * 0.7);
	// Silver lining: thin edges in front of the sun.
	// (Gold with the sun low: the sun breaking through the deck lights its edges, Lucas's target.)
	vec3 rim_c = mix(vec3(1.0, 0.7, 0.36), sun1_color, smoothstep(0.1, 0.45, s1e));
	float rim = pow(max(c1, 0.0), 10.0) * 0.25 + pow(max(c1, 0.0), 60.0) * 0.6;
	rim *= mix(1.0, 1.8, low) * (1.0 - thick) * vis1 * sun_on;
	day_cc += rim_c * rim * mix(1.0, 0.18 + 0.52 * facing, coast);

	// Night: the sky's own blue with moonlit sides and darker bases (readable, never a grey smear).
	vec3 sky_n = vec3(0.075, 0.095, 0.15) * lift;
	float light_n = mix(light, 0.5, 0.35);  // softer by moonlight: shapes, not blotches
	vec3 night_cc = mix(sky_n * 0.8, sky_n * 1.35 + moon_color * 0.06 * vism, light_n);
	night_cc += moon_color * pow(max(cm, 0.0), 8.0) * (1.0 - thick) * 0.16 * vism;  // [art1] moonlit edges
	// Twilight: the dark side of the deck goes violet, the lit side keeps the glow.
	night_cc = mix(night_cc, mix(vec3(0.21, 0.18, 0.27), glow_col, light_n * mix(0.5, 1.0, toward)), after * 0.9);

	vec3 cc = mix(night_cc, day_cc, day);
	cc = mix(cc, dust * mix(0.3, 0.9, day), storm_k * 0.6);
	cc = mix(cc, vec3(0.5, 0.53, 0.58) * mix(0.3, 1.0, day) * mix(1.0, 0.8, thick), rain * 0.7);
	// Far clouds sink into the air between (aerial perspective), more in dust.
	cc = mix(cc, col, smoothstep(1600.0, 7000.0, t) * mix(0.3, 0.45, haze));
	col = mix(col, cc, a * mix(0.82, 0.96, max(day, after)));
	return col;
}
