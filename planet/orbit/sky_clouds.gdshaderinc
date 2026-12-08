// [sky] The cloud deck of planet/orbit/orbit_sky.gdshader, anchored to the planet.
// Included after the main shader's uniforms and noise helpers.

vec3 cloud_deck(vec3 col, vec3 d, float e, float c1, float cm, float vism, float vis1, float low1, float lift) {
	// Clouds: a deck 700 m up, sampled where the view ray meets it, anchored to the planet.
	if (clouds > 0.01 && e > -0.02 && space < 0.5) {
		float rc = planet_r + 700.0;
		float b = dot(eye_pos, d);
		float c = dot(eye_pos, eye_pos) - rc * rc;
		float disc = b * b - c;
		if (disc > 0.0) {
			float t = -b + sqrt(disc);
			vec3 hit = eye_pos + d * t;
			vec3 wind = vec3(cloud_t * 3.0, 0.0, cloud_t * 1.4);
			float n = fbm((hit + wind) / 520.0);
			// [light] broken edges and smaller cloudlets (one soft blob read as a smear on the lens)
			n += (vnoise((hit + wind * 1.3) / 130.0) - 0.5) * 0.16 + (vnoise((hit + wind * 1.6) / 47.0) - 0.5) * 0.07;
			float cover = mix(0.72, 0.38, clouds);
			cover = mix(cover, 0.2, rain);
			float a = smoothstep(cover, cover + 0.16, n);
			a *= smoothstep(-0.02, 0.12, e) * (1.0 - smoothstep(1800.0, 5200.0, t) * 0.7);
			// Lit side: warm white by day, pink-orange at dusk, moon-grey at night; denser = darker underside.
			float thick = smoothstep(cover, cover + 0.35, n);
			vec3 lit_day = mix(vec3(1.0, 0.98, 0.95), vec3(0.62, 0.64, 0.7), thick * 0.6);
			lit_day = mix(lit_day, dusk * 1.1, low1 * 0.55);
			vec3 lit_night = vec3(0.16, 0.19, 0.27) * lift + moon_color * pow(max(cm, 0.0), 8.0) * (1.0 - thick) * 0.22 * vism;  // [art1] moonlit edges
			vec3 cc = mix(lit_night, lit_day, day);
			cc = mix(cc, dust * mix(0.3, 0.9, day), storm * 0.6);
			cc = mix(cc, vec3(0.5, 0.53, 0.58) * mix(0.3, 1.0, day), rain * 0.7);
			// Silver lining toward a sun.
			cc += sun1_color * pow(max(c1, 0.0), 18.0) * (1.0 - thick) * 0.6 * vis1;
			col = mix(col, cc, a * 0.92);
		}
	}
	return col;
}
