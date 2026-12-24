shader_type spatial;
// [tw-finish] The same surface from under it: straight up it is a window with the sky in it, broken by the
// ripples; flatter than that it mirrors the deep.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "res://planet/planets/tidewell/finish_lib.gdshaderinc"

varying vec3 wpos;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w.y += swell(w.xz, clock) * (1.0 - smoothstep(50.0, 160.0, distance(w.xz, CAMERA_POSITION_WORLD.xz)));
	wpos = w;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}

void fragment() {
	vec3 d = wpos - CAMERA_POSITION_WORLD;
	float dist = length(d);
	d /= dist;
	vec2 p = wpos.xz;
	vec2 g = dnoise(p * 0.45 + vec2(clock * 0.2, clock * 0.33)).yz * 0.16
		+ dnoise(p * vec2(1.2, 1.7) + vec2(-clock * 0.35, clock * 0.5)).yz * 0.11
		+ dnoise(p * 3.4 + vec2(clock * 0.6, -clock * 0.4)).yz * 0.05;
	vec3 n = normalize(vec3(g.x, -1.0, g.y));
	vec3 out_d = refract(d, n, 1.33);
	float window = smoothstep(0.0, 0.32, dot(out_d, out_d) > 0.0 ? -dot(out_d, n) : 0.0);
	vec3 sky = vec3(0.30, 0.78, 0.76) * 0.9;
	float s = max(dot(normalize(out_d + vec3(0.0, 1e-3, 0.0)), sun_dir), 0.0);
	sky += vec3(1.0, 0.98, 0.82) * (pow(s, 5.0) * 0.55 + pow(s, 60.0) * 3.0);
	vec3 back = water_col(reflect(d, n)) * 1.25 + vec3(0.02, 0.10, 0.10) * smoothstep(0.55, 0.95, abs(g.x + g.y) * 5.0);
	vec3 c = mix(back, sky, window);
	c = mix(vec3(0.085, 0.085, 0.055) * (0.7 + 0.6 * vnoise(p * 0.7)), c, under_clean);
	ALBEDO = mix(c, water_col(d), water_haze(dist) * 0.94);
}
