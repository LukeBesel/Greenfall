shader_type spatial;
// [rime-finish] The aurora curtains that wake over Rime at 100% clean
// (planet/planets/rime/rime_finish.gd). A tall band of sky far from the camera. UV.x runs along
// the band (0..1), UV.y from the hem (0) to the top (1). Slow: nothing here moves faster than a
// curtain in still air, and there is no pulse.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform float strength = 0.0;
uniform float t_slow = 0.0;
uniform float phase = 0.0;
uniform float rays = 46.0;
uniform vec3 lo : source_color = vec3(0.18, 0.9, 0.5);
uniform vec3 hi : source_color = vec3(0.46, 0.3, 1.0);
uniform vec3 fringe : source_color = vec3(0.9, 0.3, 0.6);

float h11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float n1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(h11(i), h11(i + 1.0), f);
}

void vertex() {
	// The curtain's folds drift sideways; the top leans a little more than the hem.
	float sway = sin(UV.x * 9.0 + t_slow * 0.11 + phase) + 0.5 * sin(UV.x * 23.0 - t_slow * 0.07 + phase * 2.0);
	VERTEX += NORMAL * sway * (10.0 + 14.0 * UV.y);
}

void fragment() {
	float x = UV.x;
	float y = UV.y;
	// Fine vertical rays under broad slow folds.
	float fine = n1(x * rays + phase * 7.0 + t_slow * 0.035);
	float fold = n1(x * 7.0 - t_slow * 0.02 + phase * 3.0);
	float ray = mix(0.22, 1.0, fine * fine) * mix(0.3, 1.0, smoothstep(0.15, 0.75, fold));
	// A bright hem that fades upward; the rays reach to different heights.
	float reach_y = mix(0.55, 1.0, n1(x * 15.0 + phase * 5.0 - t_slow * 0.015));
	float hem = smoothstep(0.0, 0.07, y);
	float up = pow(clamp(1.0 - y / reach_y, 0.0, 1.0), 1.7);
	float ends = smoothstep(0.0, 0.16, x) * smoothstep(1.0, 0.84, x);
	float m = hem * up * ray * ends;
	// A soft veil behind the rays, so the curtain is a sheet of light and not a comb.
	float veil = hem * pow(clamp(1.0 - y / reach_y, 0.0, 1.0), 2.6) * ends * mix(0.35, 1.0, smoothstep(0.1, 0.8, fold)) * 0.22;
	vec3 col = mix(lo, hi, smoothstep(0.12, 0.7, y / reach_y));
	// The lowest hem turns rose where the folds are brightest.
	col = mix(col, fringe, (1.0 - smoothstep(0.0, 0.09, y)) * 0.55 * smoothstep(0.4, 0.9, fold));
	ALBEDO = col * (m + veil) * strength;
}
