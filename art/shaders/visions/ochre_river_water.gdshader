shader_type spatial;
// The river of Ochre's first vision. The world stands on its head below this sheet
// (story/visions/ochre_river.gd), so the water only has to be water: dark where one looks down into
// it, clear mirror where one looks along it, and sky on every ripple that leans away.
render_mode unshaded, shadows_disabled, blend_mix, depth_draw_never;
#include "res://art/shaders/vision_noise.gdshaderinc"
#include "res://art/shaders/vision_sky.gdshaderinc"
uniform vec3 water : source_color = vec3(0.14, 0.17, 0.12);
uniform float now = 0.0;
uniform vec4 rings[8];   // x, z, first second, strength: where a muzzle touches the water
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float swell(vec2 p) {
	return vn2(p * vec2(0.5, 1.1) + vec2(now * 0.22, now * 0.1)) + 0.4 * vn2(p * vec2(1.5, 2.9) - vec2(now * 0.3, -now * 0.24));
}

void fragment() {
	vec3 to = wp - CAMERA_POSITION_WORLD;
	float dist = length(to);
	vec3 v = to / dist;
	vec2 p = wp.xz;
	float h = swell(p);
	vec2 g = vec2(swell(p + vec2(0.3, 0.0)) - h, swell(p + vec2(0.0, 0.3)) - h) * 0.32;
	// Long lanes where the breeze touches the water, still glass between them.
	float breeze = smoothstep(0.42, 0.72, vfbm(p * vec2(0.02, 0.055) + vec2(now * 0.018, 0.0)));
	g *= mix(0.16, 0.95, breeze) * mix(1.0, 0.45, smoothstep(20.0, 160.0, dist));
	vec2 rg = vec2(0.0);
	for (int i = 0; i < 8; i++) {
		vec2 q = p - rings[i].xy;
		float r = length(q);
		float age = now - rings[i].z;
		float a = rings[i].w * exp(-r * 0.42) * smoothstep(0.0, 0.8, age * 0.75 - r) * smoothstep(0.02, 0.25, r);
		rg += q / max(r, 0.01) * cos(r * 9.0 - now * 5.2) * a;
	}
	g += rg;
	vec3 n = normalize(vec3(-g.x, 1.0, -g.y));
	float f = 0.05 + 0.95 * pow(1.0 - clamp(-v.y, 0.0, 1.0), 4.0);
	vec3 r = reflect(v, n);
	r.y = abs(r.y);
	float lean = clamp(length(g) * 4.2, 0.0, 0.85);
	float body = (1.0 - f) * 0.7;
	ALBEDO = mix(water, vsky(r, TIME, 0.35), clamp(lean * 0.75 + f * 0.2, 0.0, 1.0));
	ALPHA = clamp(1.0 - (1.0 - body) * (1.0 - lean), 0.0, 1.0);
}
