shader_type spatial;
// Rocket smoke in the last vision: billboards born along the climb, swelling and drifting.
// INSTANCE_CUSTOM = birth (s), life (s), final size (m), seed.
render_mode unshaded, depth_draw_never, shadows_disabled, cull_disabled, blend_mix;
#include "res://art/shaders/vision_noise.gdshaderinc"
uniform float now = 0.0;
uniform vec3 lit : source_color = vec3(0.9, 0.84, 0.78);
uniform vec3 shade : source_color = vec3(0.42, 0.41, 0.44);
uniform vec3 fire : source_color = vec3(1.0, 0.62, 0.3);
uniform vec3 wind = vec3(1.0, 0.0, 0.0);
varying float age;
varying float k;
varying float sd;

void vertex() {
	age = now - INSTANCE_CUSTOM.x;
	k = clamp(age / INSTANCE_CUSTOM.y, 0.0, 1.0);
	sd = INSTANCE_CUSTOM.w;
	float s = age < 0.0 ? 0.0 : INSTANCE_CUSTOM.z * (0.18 + 0.82 * sqrt(k));
	vec3 o = MODEL_MATRIX[3].xyz + wind * max(age, 0.0);
	float a = sd * 6.283 + age * 0.05;
	vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy * s;
	vec3 r = INV_VIEW_MATRIX[0].xyz;
	vec3 u = INV_VIEW_MATRIX[1].xyz;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(o + r * q.x + u * q.y, 1.0);
	COLOR.rg = q / max(s, 0.001);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float n = vfbm(p * 1.6 + sd * 31.0 + age * 0.05);
	float d = length(p) + (n - 0.5) * 0.9;
	float a = smoothstep(0.85, 0.25, d);
	float l = clamp(0.5 + COLOR.g * 0.7 + COLOR.r * 0.35 + (n - 0.5) * 1.1, 0.0, 1.0);
	vec3 c = mix(shade, lit, l);
	c = mix(c, fire * 2.2, exp(-max(age, 0.0) * 2.2) * 0.9);
	ALBEDO = c;
	ALPHA = a * 0.8 * (1.0 - smoothstep(0.55, 1.0, k)) * smoothstep(0.0, 0.12, age);
}
