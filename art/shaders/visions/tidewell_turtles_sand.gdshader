shader_type spatial;
// The beach of the small turtles: dry sand combed by the wind, and the smooth dark strip the waves
// keep wet, which mirrors the night.
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/vision_noise.gdshaderinc"
#include "res://art/shaders/visions/tidewell_turtles_night.gdshaderinc"
uniform vec3 sand_a : source_color = vec3(0.66, 0.6, 0.5);
uniform vec3 sand_b : source_color = vec3(0.76, 0.71, 0.61);
varying vec3 wp;

void vertex() {
	VERTEX.y = lay(VERTEX.xz);
	wp = VERTEX;
}

// Wind ripples a hand's breadth apart, and grains.
float combed(vec2 p) {
	float wave = sin((p.y * 0.86 + p.x * 0.3) * 58.0 + vn2(p * 1.4) * 9.0);
	return 0.0028 * wave * (0.35 + 0.65 * vn2(p * 0.9 + 4.0)) + 0.0032 * vn2(p * 46.0);
}

void fragment() {
	vec3 to = (INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz;
	float dist = length(to);
	vec3 v = to / dist;
	vec2 p = wp.xz;
	float wet = 1.0 - smoothstep(-1.95, -1.2, p.y + 0.13 * sin(p.x * 1.1) + 0.05 * sin(p.x * 3.7));
	float near = (1.0 - smoothstep(2.0, 7.0, dist)) * (1.0 - wet);
	float e = 0.006;
	float h = combed(p);
	vec2 g = vec2(combed(p + vec2(e, 0.0)) - h, combed(p + vec2(0.0, e)) - h) / e * near;
	float y = lay(p);
	g += vec2(lay(p + vec2(0.01, 0.0)) - y, lay(p + vec2(0.0, 0.01)) - y) / 0.01;
	vec3 n = normalize(vec3(-g.x, 1.0, -g.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 c = mix(sand_a, sand_b, vfbm(p * 1.7));
	c *= 0.8 + 0.4 * mix(0.5, vh21(floor(p * 420.0)), near);
	c *= mix(1.0, 0.4, wet);
	ALBEDO = c;
	ROUGHNESS = mix(0.95, 0.3, wet);
	SPECULAR = mix(0.15, 0.4, wet);
	if (wet > 0.01) {
		vec3 r = reflect(v, normalize(vec3(0.02 * (vn2(p * 5.0) - 0.5), 1.0, 0.02 * (vn2(p * 5.0 + 9.0) - 0.5))));
		r.y = abs(r.y) + 0.01;
		float f = 0.03 + 0.7 * pow(1.0 - clamp(-v.y, 0.0, 1.0), 4.0);
		EMISSION = wet * (night(r, 0.0) * f + moon_col * moon_path(v, vec2(0.0), 0.05) * 0.3);
	}
}
