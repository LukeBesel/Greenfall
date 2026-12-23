shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
// Ochre's water, for the way home (story/finish/homecoming_worlds.gd): the bed of the planet's own canyon
// (the same field as planet_ochre), filled from the spring outwards. k 0..1: how far it has run.
#include "res://art/shaders/planet_lib.gdshaderinc"

uniform float k = 0.0;
uniform vec3 spring = vec3(0.0, 0.0, 1.0);
uniform float reach = 0.75;
varying vec3 o_p;
varying vec3 w_n;
varying vec3 w_p;

void vertex() {
	o_p = VERTEX;
	w_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	w_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 p = normalize(o_p);
	vec3 wv = pl_warp(p * 1.8 + seed, 4);
	float ground = pl_fbmd(p * 1.7 + wv * 0.9 + seed, 6, 0.5, 1.4).x;
	vec3 cw = pl_warp(p * 2.2 + 4.0, 4) * 1.1;
	float off = abs(pl_fbm(p * 3.3 + cw + 2.0, 5) - 0.5);
	float w = max(fwidth(off), 0.0004);
	float far = distance(p, normalize(spring)) + 0.05 * (pl_noise(p * 9.0) - 0.5);
	float run = 1.0 - smoothstep(k * reach - 0.04, k * reach, far);
	float bed = smoothstep(-0.12, 0.02, ground) * run;
	float water = (1.0 - smoothstep(0.007, 0.007 + w * 1.5, off)) * bed;
	float bank = (1.0 - smoothstep(0.012, 0.045, off)) * bed;
	vec3 ng = normalize(w_n);
	vec3 v = normalize(CAMERA_POSITION_WORLD - w_p);
	vec3 lit = pl_light2(ng, ng, 0.1, 0.4) + vec3(0.03, 0.035, 0.04);
	vec3 blue = vec3(0.03, 0.33, 0.5) * lit * 1.25 + pl_spec2(ng, ng, v, 60.0, 0.12);
	vec3 green = vec3(0.13, 0.27, 0.07) * lit;
	ALBEDO = mix(green, blue, water);
	ALPHA = max(water * 0.96, bank * 0.8);
}
