// Shapes beside colours (Settings.show_shapes, docs/ACCESS.md): a faint hatch that marks trash
// without its colour. `cb_pattern` is one global for every shader, 0 while the setting is off
// (Settings.apply_accessibility sets it). Call cb_hatch only behind `if (cb_pattern > 0.0)`,
// and on anything as large as the ground also between `#ifdef CB_PATTERN` (art/hatch.gd).
global uniform float cb_pattern;

float cb_lines(vec3 p, vec3 axis, float step_m) {
	float px = (abs(dot(dFdx(p), axis)) + abs(dot(dFdy(p), axis))) / step_m;
	float d = abs(fract(dot(p, axis) / step_m) - 0.5) * 2.0;
	float soft = clamp(px, 0.02, 0.5);
	return mix(smoothstep(0.5 - soft, 0.5 + soft, d), 0.5, smoothstep(0.3, 0.7, px));
}

// 0..1 lines of a pattern fixed in space, `step_m` apart. `up` is the planet's up at `p`. Planes
// cut the ground, so near the pole of their axis the lines would spread out: there the other axis
// fades in, so the globe shows no join between the two. Lines too fine for the screen settle to their
// even shade, so they never shimmer.
float cb_hatch(vec3 p, vec3 up, float step_m) {
	float other = smoothstep(0.78, 0.94, abs(dot(up, vec3(0.6, 0.0, 0.8))));
	return mix(cb_lines(p, vec3(0.6, 0.0, 0.8), step_m), cb_lines(p, vec3(-0.8, 0.0, 0.6), step_m), other);
}
