shader_type spatial;
// The sea's surface seen from below: a bright window of sky straight up, broken by the waves, and
// the dim mirror of the deep everywhere else.
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://art/shaders/vision_noise.gdshaderinc"
uniform vec3 window : source_color = vec3(0.75, 0.95, 0.92);
uniform vec3 deep : source_color = vec3(0.05, 0.28, 0.32);
uniform vec3 sun_at = vec3(0.0);
uniform float power = 1.6;
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float waves(vec2 p) {
	float t = TIME;
	return vn2(p * 0.16 + vec2(t * 0.16, t * 0.1)) * 1.0 + vn2(p * 0.42 - vec2(t * 0.22, -t * 0.17)) * 0.5
		+ vn2(p * 1.1 + vec2(-t * 0.35, t * 0.3)) * 0.22;
}

void fragment() {
	float e = 0.25;
	float h = waves(wp.xz);
	vec2 g = vec2(waves(wp.xz + vec2(e, 0.0)) - h, waves(wp.xz + vec2(0.0, e)) - h) / e;
	vec3 to = normalize(wp - CAMERA_POSITION_WORLD);
	float up = to.y + dot(g, to.xz) * 0.55;
	float w = smoothstep(0.42, 0.86, up);
	vec3 d = normalize(sun_at - wp);
	vec2 off = (wp.xz - sun_at.xz) / 15.0 + g * 1.6;
	float sun = exp(-dot(off, off));
	vec3 c = mix(deep, window, w * 0.75);
	c += window * power * sun * (0.55 + 0.9 * smoothstep(0.2, 0.7, length(g)));
	c += window * 0.25 * smoothstep(0.35, 0.8, length(g)) * w;
	ALBEDO = c;
}
