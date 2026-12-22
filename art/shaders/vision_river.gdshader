shader_type spatial;
// The Wend before it had a name: still water that mirrors the vision's own sky.
render_mode unshaded, shadows_disabled;
#include "res://art/shaders/vision_noise.gdshaderinc"
#include "res://art/shaders/vision_sky.gdshaderinc"
uniform vec3 water : source_color = vec3(0.05, 0.09, 0.09);
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 v = normalize(wp - CAMERA_POSITION_WORLD);
	float far = clamp(length(wp - CAMERA_POSITION_WORLD) / 260.0, 0.0, 1.0);
	vec2 p = wp.xz;
	float e = 0.4;
	float h = vn2(p * 0.5 + TIME * 0.3) + vn2(p * 1.6 - TIME * 0.4) * 0.4;
	vec2 g = vec2(vn2((p + vec2(e, 0)) * 0.5 + TIME * 0.3) + vn2((p + vec2(e, 0)) * 1.6 - TIME * 0.4) * 0.4 - h,
		vn2((p + vec2(0, e)) * 0.5 + TIME * 0.3) + vn2((p + vec2(0, e)) * 1.6 - TIME * 0.4) * 0.4 - h);
	vec3 n = normalize(vec3(-g.x * mix(0.16, 0.05, far), 1.0, -g.y * mix(0.16, 0.05, far)));
	vec3 r = reflect(v, n);
	r.y = abs(r.y);
	float f = 0.04 + 0.96 * pow(1.0 - clamp(dot(-v, n), 0.0, 1.0), 5.0);
	ALBEDO = mix(water, vsky(r, TIME, 0.6), clamp(f * 1.3, 0.0, 1.0));
}
