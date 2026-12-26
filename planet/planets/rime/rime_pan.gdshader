shader_type spatial;
// [rime-finish] The sheet of lake ice the lead opens in (planet/planets/rime/rime_finish.gd): wind-
// packed snow over ice with patches of bare blue ice, laid on the ground round the lead so the
// water always opens in ice, whatever the ground beside the camp is. UV.x = -1..1 across the
// sheet, UV.y = metres along it, UV2.x = metres from the nearer end. show: 0 not there .. 1.
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform float show = 1.0;
uniform vec3 snow_col : source_color = vec3(0.68, 0.74, 0.82);
uniform vec3 ice_col : source_color = vec3(0.42, 0.6, 0.72);

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

varying vec2 flat_pos;

void vertex() {
	flat_pos = VERTEX.xz;
}

void fragment() {
	vec2 p = flat_pos;
	float n1 = vnoise(p * 0.22) * 0.6 + vnoise(p * 0.7 + 9.0) * 0.4;
	float n2 = vnoise(p * 2.6 + 3.0);
	// A ragged shore: the sheet thins out unevenly toward its sides and ends.
	float side = 1.0 - abs(UV.x);
	float ends = clamp(UV2.x / 7.0, 0.0, 1.0);
	float body = min(side * 1.5, ends) + (n1 - 0.5) * 0.5;
	float k = smoothstep(0.08, 0.42, body);
	// Bare ice where the wind keeps the snow off, snow in soft drifts between.
	float bare = smoothstep(0.56, 0.72, n1 + (n2 - 0.5) * 0.12);
	ALBEDO = mix(snow_col * (0.93 + 0.07 * n2), ice_col * (0.85 + 0.15 * n2), bare * 0.75);
	ROUGHNESS = mix(0.92, 0.22, bare * 0.8);
	SPECULAR = mix(0.2, 0.55, bare);
	ALPHA = k * show * mix(1.0, 0.92, bare);
}
