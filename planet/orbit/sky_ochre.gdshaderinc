// [sky] Ochre's own sky features on the globe, called from planet_extras (sky_planets.gdshaderinc).
// Its uniforms all start ochre_ and are set from data/globe_skies/ochre.json "shader"; at their
// defaults the feature is off and costs one branch.

// The hot inner desert. While the land is dirty: a tall ochre dust band over the horizon that
// brightens toward the suns, heat shimmer wavering on the skyline at midday, and soft veils of
// blown dust drifting through the low sky. As the planet heals the dust settles: the dome turns a
// deep clear teal-blue over a sand-pink horizon, sunsets burn redder, and the dry night shows the
// densest stars and the brightest galaxy of the five worlds.
uniform float ochre_on = 0.0;
uniform vec3 ochre_band : source_color = vec3(0.94, 0.63, 0.36);   // the dust band (lit side)
uniform float ochre_band_h = 0.3;                                   // how high it stands (elevation)
uniform vec3 ochre_teal : source_color = vec3(0.06, 0.33, 0.55);   // the healed zenith
uniform vec3 ochre_mid : source_color = vec3(0.28, 0.56, 0.74);    // the healed mid sky
uniform vec3 ochre_rose : source_color = vec3(0.95, 0.78, 0.7);    // the healed horizon (sand-pink)
uniform float ochre_grade = 0.6;     // how far the healed grade pulls the dome
uniform float ochre_shimmer = 1.0;   // heat shimmer on the skyline by day
uniform float ochre_veils = 1.0;     // blown dust veils (dirty land only)
uniform float ochre_fire = 1.0;      // redder, richer sunsets on a healed planet
uniform float ochre_night = 1.0;     // the extra stars and galaxy of the dry night (healed)

vec3 ochre_extras(vec3 col, vec3 d, float e, float c1, float s1e, inout float occl, bool cube) {
	if (ochre_on < 0.5) {
		return col;
	}
	float h = clamp(e, 0.0, 1.0);
	float dusty = clamp(0.55 * haze + 0.45 * (1.0 - clarity), 0.0, 1.0) * (1.0 - storm * 0.5);
	float sunlit = day * smoothstep(-0.04, 0.12, s1e);       // the suns are up
	float golden = 1.0 - smoothstep(0.0, 0.5, s1e);          // as orbit_sky's golden hour
	vec3 dh = d - up_dir * e;
	vec3 sh = sun1_dir - up_dir * s1e;
	float side = dot(dh, sh) / max(length(dh) * length(sh), 1e-4) * 0.5 + 0.5;
	// Keep the sun discs and the moon out of the grades (they are drawn already).
	float c2 = dot(d, sun2_dir);
	float discs = max(smoothstep(0.9975, 0.9995, c1), smoothstep(0.9985, 0.9997, c2));
	discs = max(discs, smoothstep(0.9993, 0.9997, dot(d, moon_dir)));

	// 1. The healed desert sky: deep teal overhead, a clear blue mid sky, sand-pink on the horizon.
	float heal = clarity * sunlit * (1.0 - golden * 0.85) * ochre_grade * (1.0 - discs);
	if (heal > 0.001) {
		vec3 target = mix(ochre_rose, ochre_mid, smoothstep(0.0, 0.22, h));
		target = mix(target, ochre_teal, smoothstep(0.2, 0.85, h));
		// The glow round the suns stays theirs: the grade thins toward them.
		float near_sun = pow(max(c1, 0.0), 8.0);
		col = mix(col, target, heal * (1.0 - 0.8 * near_sun));
	}

	// 2. The dust band: ochre, tall, brightest toward the suns (forward scatter), dimming the sky
	//    above the haze less than the horizon. It warms a low sun into an orange disc.
	float band = (1.0 - smoothstep(0.0, ochre_band_h * mix(0.55, 1.0, dusty), h)) * step(-0.08, e);
	float fwd = pow(max(c1, 0.0), 5.0);
	vec3 band_c = mix(ochre_band * 0.82, ochre_band * 1.18 + vec3(0.06, 0.03, 0.0), fwd);
	band_c = mix(band_c, dusk * 0.8, golden * 0.6);
	col = mix(col, band_c * mix(0.25, 1.0, day), dusty * band * band * 0.62 * mix(0.35, 1.0, sunlit));

	if (cube) {
		return col;  // the radiance map: no shimmer, veils or stars
	}

	// 3. Heat shimmer: the skyline wavers in thin bright lines at midday (calm and slow).
	float noon = sunlit * (1.0 - golden);
	float sky_line = 1.0 - smoothstep(0.0, 0.035, abs(e - 0.004));
	if (noon * sky_line * ochre_shimmer > 0.001) {
		float wob = vnoise(d * 55.0 + vec3(0.0, cloud_t * 0.35, 0.0)) * 6.0;
		float lines = 0.5 + 0.5 * sin(e * 1100.0 + wob + cloud_t * 1.7);
		col *= 1.0 + (lines - 0.5) * 0.07 * noon * sky_line * mix(1.0, 0.55, clarity) * ochre_shimmer;
		col += ochre_band * 0.05 * noon * (1.0 - smoothstep(0.0, 0.012, abs(e - 0.002))) * mix(1.0, 0.4, clarity);  // the mirage line
	}

	// 4. Blown dust veils: long soft streaks drifting through the low sky while the land is dirty.
	float veil_amt = dusty * ochre_veils * (1.0 - smoothstep(0.04, 0.42, h)) * smoothstep(-0.02, 0.03, e) * mix(0.3, 1.0, day);
	if (veil_amt > 0.002) {
		vec3 wind = vec3(cloud_t * 0.0016, 0.0, cloud_t * 0.0009);
		vec3 q = dh * 5.5 + up_dir * (e * 26.0) + wind;
		float v = vnoise(q) * 0.65 + vnoise(q * 2.3 + vec3(3.1, 1.7, 5.2) + wind * 1.6) * 0.35;
		v = smoothstep(0.42, 0.78, v);
		vec3 veil_c = mix(ochre_band * 0.78, ochre_band * 1.12 + vec3(0.05), fwd);
		veil_c = mix(veil_c, dusk, golden * 0.5) * mix(0.25, 1.0, day);
		col = mix(col, veil_c, v * veil_amt * 0.34);
	}

	// 5. Fiery sunsets once the air is clean: the warm sky toward the sun runs richer and redder.
	float fire = clarity * ochre_fire * golden * day * smoothstep(-0.12, 0.02, s1e + 0.1) * (1.0 - discs);
	if (fire > 0.001) {
		float lum = dot(col, vec3(0.3, 0.59, 0.11));
		float warm_side = side * side * (1.0 - smoothstep(0.0, 0.5, h));
		col = mix(vec3(lum), col, 1.0 + 0.45 * fire * warm_side);
		col += vec3(0.26, 0.05, 0.0) * exp(-h * 16.0) * warm_side * fire;
		col = max(col, vec3(0.0));
	}

	// 6. The dry night: more faint stars and a brighter galaxy as the planet heals.
	float dark = night_depth();
	float clear_n = clarity * ochre_night * dark * (1.0 - storm) * smoothstep(0.0, 0.25, e);
	if (clear_n > 0.001 && space < 0.5) {
		vec3 sd = star_dir(d);
		float lane;
		float gal = galaxy_band(sd, lane);
		vec3 gal_col = mix(vec3(0.62, 0.62, 0.84), vec3(0.98, 0.86, 0.72), clamp(pow(max(dot(sd, GALAXY_CORE), 0.0), 2.0), 0.0, 1.0));
		col += gal_col * gal * 0.16 * clear_n * smoothstep(0.55, 1.0, dark);
		float glare = pow(max(dot(d, moon_dir), 0.0), 60.0) * smoothstep(-0.03, 0.05, dot(moon_dir, up_dir));
		vec3 st = star_layer(sd, 230.0, 0.07 * (1.0 - 0.7 * lane) * mix(0.6, 1.4, clamp(gal * 1.2, 0.0, 1.0)), 0.17, 6.0, dark, 1.0, 0.0, 0.0);
		col += st * clear_n * 0.8 * (1.0 - 0.85 * glare) * (1.0 - occl);
	}
	return col;
}
