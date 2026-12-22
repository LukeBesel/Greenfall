shader_type spatial;
// Soft light in the air or the water: sunbeams (mode 0, additive look on tall cards) and sheets of
// mist (mode 1, wide flat or upright cards). Fades where it meets the picture's edges and near the eye.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix, fog_disabled;
#include "res://art/shaders/vision_noise.gdshaderinc"
uniform int mode = 0;
uniform vec4 color : source_color = vec4(0.8, 1.0, 0.95, 0.3);
uniform float speed = 0.12;
uniform float scale = 6.0;
uniform float near_m = 5.0;
uniform float seed = 0.0;
uniform float far_m = 400.0;
varying float dist;
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	dist = length(VERTEX);
	float a;
	if (mode == 0) {
		float x = UV.x * scale + seed * 13.0;
		float b = vn2(vec2(x + TIME * speed, TIME * speed * 0.7)) * 0.6 + vn2(vec2(x * 2.7 - TIME * speed * 1.3, seed)) * 0.4;
		a = smoothstep(0.42, 0.85, b);
		a *= smoothstep(0.0, 0.22, UV.x) * smoothstep(1.0, 0.78, UV.x);
		a *= pow(1.0 - UV.y, 1.2) * smoothstep(0.0, 0.05, UV.y);
	} else {
		vec2 q = wp.xz / scale + seed * 7.0;
		if (mode == 2) {
			q = vec2(UV.x * 3.0, UV.y * 1.2) + seed * 7.0;
		}
		a = smoothstep(0.32, 0.78, vfbm(q + vec2(TIME * speed, TIME * speed * 0.3)));
		vec2 e = smoothstep(vec2(0.0), vec2(0.28), UV) * smoothstep(vec2(1.0), vec2(0.72), UV);
		a *= e.x * e.y;
	}
	ALBEDO = color.rgb;
	ALPHA = clamp(a * color.a * smoothstep(near_m * 0.3, near_m, dist) * smoothstep(far_m, far_m * 0.6, dist), 0.0, 1.0);
}
