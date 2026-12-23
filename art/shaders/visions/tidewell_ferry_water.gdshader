shader_type spatial;
// The calm sea of Tidewell's ferry vision. The set stands on its own mirrored copy; this sheet lies
// between them: clear at a low angle, deep green looking down, broken by ripples of sky, with a
// long shaking path of light under every lamp.
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
#include "res://art/shaders/vision_noise.gdshaderinc"
#include "res://art/shaders/vision_sky.gdshaderinc"
uniform vec3 deep : source_color = vec3(0.03, 0.09, 0.11);
uniform float now = 0.0;
uniform vec4 lamp_at[14];    // where (from the set's own middle), and how bright
uniform vec4 lamp_col[14];   // colour, and how wide its path is
uniform vec3 lift = vec3(0.0);
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float swell(vec2 p) {
	return vn2(p * vec2(0.35, 0.8) + now * vec2(0.1, 0.22)) + 0.45 * vn2(p * vec2(1.3, 2.6) - now * vec2(0.17, 0.4));
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD - lift;
	vec3 to = wp - CAMERA_POSITION_WORLD;
	float dist = length(to);
	vec3 v = to / dist;
	vec2 p = wp.xz;
	float h = swell(p);
	vec2 g = vec2(swell(p + vec2(0.25, 0.0)) - h, swell(p + vec2(0.0, 0.25)) - h);
	float near = 1.0 / (1.0 + dist * 0.03);
	vec3 n = normalize(vec3(-g.x * 0.2 * near, 1.0, -g.y * 0.3 * near));
	vec3 r = reflect(v, n);
	r.y = abs(r.y) + 0.015;
	float f = 0.05 + 0.95 * pow(1.0 - clamp(dot(-v, n), 0.0, 1.0), 4.0);
	// Wide lazy bands where a breath of wind touches it.
	float band = smoothstep(0.45, 0.8, vn2(p * vec2(0.012, 0.045) + now * 0.015));
	float s = clamp(0.14 + 0.5 * band + 1.5 * abs(g.y), 0.0, 0.85);
	float a = clamp(1.0 - f * (1.0 - s), 0.02, 1.0);
	vec3 sky = vsky(normalize(r), now, 0.0) * mix(1.0, 0.86, band);
	vec3 c = (deep * (1.0 - f) + sky * f * s) / a;
	vec3 glint = vec3(0.0);
	float flat_v = max(length(v.xz), 0.001);
	float dip = v.y / flat_v;
	for (int i = 0; i < 14; i++) {
		if (lamp_at[i].w <= 0.001) {
			continue;
		}
		vec3 m = vec3(lamp_at[i].x, -lamp_at[i].y, lamp_at[i].z) - eye;
		float flat_m = max(length(m.xz), 0.1);
		float side = (v.x * m.z - v.z * m.x) / (flat_v * flat_m) + g.x * 0.05 * near;
		float up = dip - m.y / flat_m;
		float wide = lamp_col[i].w;
		float tall = abs(m.y / flat_m) * 0.55 + wide * 3.0;
		float k = exp(-side * side / (wide * wide)) * exp(-up * up / (tall * tall));
		glint += lamp_col[i].rgb * k * lamp_at[i].w * step(0.0, dot(v.xz, m.xz));
	}
	glint *= 0.35 + 1.3 * smoothstep(-0.05, 0.1, g.y);
	ALBEDO = c + glint / a;
	ALPHA = a;
}
