shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
// The smoke that lay over Anvil, for the way home (story/finish/homecoming_worlds.gd): it tears open and
// clears. k 0 thick, 1 gone.
#include "res://art/shaders/planet_lib.gdshaderinc"

uniform float k = 0.0;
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
	vec3 q = p * vec3(2.2, 4.4, 2.2);
	float n = pl_fbm(q + pl_warp(q * 0.8 + 2.0, 4) * 0.9, 6);
	float thick = smoothstep(k * 1.1 - 0.12, k * 1.1 + 0.3, n + 0.12);
	vec3 ng = normalize(w_n);
	vec3 v = normalize(CAMERA_POSITION_WORLD - w_p);
	vec3 lit = pl_light2(ng, ng, 0.2, 0.7) + 0.02;
	vec3 smoke = mix(vec3(0.12, 0.07, 0.045), vec3(0.42, 0.25, 0.15), smoothstep(0.3, 0.7, n)) * lit;
	float smoke_a = thick * (1.0 - k) * 0.96 * smoothstep(0.0, 0.25, abs(dot(ng, v)));
	// What is left is clean air: a thin blue edge where the sun reaches it.
	float edge = pow(1.0 - abs(dot(ng, v)), 2.6);
	vec3 air = vec3(0.2, 0.42, 0.8) * lit;
	float air_a = edge * 0.75 * k * pl_daylight(ng);
	ALPHA = max(smoke_a, air_a);
	ALBEDO = mix(air, smoke, smoke_a / max(smoke_a + air_a, 0.001));
}
