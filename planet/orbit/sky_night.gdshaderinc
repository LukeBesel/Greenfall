// [sky] The night sky of planet/orbit/orbit_sky.gdshader: stars (fixed in space, turning with the suns).
// Included after the main shader's uniforms and noise helpers.

vec3 night_stars(vec3 col, vec3 d, float e, float clear_sky, bool cube) {
	// Stars, fixed in space (they turn with the suns).
	if (day < 0.6 && !cube) {
		// [art1] Round points of mixed size and colour (they were square cells of one size).
		vec3 sp = star_dir(d) * 260.0;
		vec3 cell = floor(sp);
		float pick = hash3(cell);
		if (pick > 0.986) {
			float mag = hash3(cell + 7.0);
			float r = length(fract(sp) - 0.5) * mix(2.6, 1.7, mag * mag);
			float st = pow(clamp(1.0 - r, 0.0, 1.0), 1.5) * (0.5 + 2.6 * mag * mag * mag);
			vec3 tint = mix(vec3(1.0, 0.86, 0.7), vec3(0.75, 0.86, 1.0), hash3(cell + 3.0));
			col += tint * st * (1.0 - day / 0.6) * smoothstep(0.0, 0.15, e) * clear_sky;
		}
	}
	return col;
}
