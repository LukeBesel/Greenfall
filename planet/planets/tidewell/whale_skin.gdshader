shader_type spatial;
// The whale's skin (whale.gd): blue grey above, pale below, throat grooves, the line of its mouth,
// barnacles, wet highlights. Everything is placed on the model's own shape, not on a texture.
render_mode diffuse_burley, specular_schlick_ggx;

#include "whale_bend.gdshaderinc"

uniform vec3 back : source_color = vec3(0.17, 0.235, 0.3);
uniform vec3 side : source_color = vec3(0.29, 0.38, 0.45);
uniform vec3 belly : source_color = vec3(0.83, 0.85, 0.81);

const float STOUT = 1.17;  // whale.gd STOUT

varying vec3 at;  // in lengths, before the body was made stouter
varying vec4 part;

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

// Barnacles: pale rings in some cells of a grid.
float barnacles(vec2 p, float much) {
	vec2 i = floor(p);
	vec2 o = vec2(h21(i + 3.1), h21(i + 7.7)) * 0.5 + 0.25;
	float d = length(fract(p) - o);
	float r = 0.1 + 0.14 * h21(i + 1.7);
	return h21(i + 5.3) < much ? smoothstep(r, r * 0.75, d) * (0.55 + 0.45 * smoothstep(r * 0.2, r * 0.5, d)) : 0.0;
}

void vertex() {
	at = VERTEX / size_m / vec3(STOUT, STOUT, 1.0);
	part = CUSTOM0;
	whale_bend(VERTEX, NORMAL, CUSTOM0);
}

void fragment() {
	float mottle = vnoise(at.xz * 34.0 + at.y * 20.0) * 0.6 + vnoise(at.zy * 90.0 + at.x * 50.0) * 0.4;
	vec3 c = mix(side, back, smoothstep(-0.02, 0.055, at.y + (mottle - 0.5) * 0.03));
	if (part.y < 0.5) {
		// Pale from the jaw to the navel, grey on the tail stock.
		float edge = -0.042 - 0.05 * smoothstep(0.05, -0.3, at.z) + (vnoise(at.zx * 26.0) - 0.5) * 0.028;
		float pale = smoothstep(edge + 0.006, edge - 0.008, at.y);
		c = mix(c, belly * (0.86 + 0.14 * mottle), pale);
		// The throat's grooves run from the chin to the navel.
		float round_ = atan(at.x, -(at.y + 0.015));
		float groove = abs(fract(round_ * 6.4) - 0.5) * 2.0;
		float where_ = smoothstep(-0.06, 0.02, at.z) * smoothstep(0.485, 0.45, at.z) * smoothstep(1.35, 1.15, abs(round_)) * pale;
		c *= 1.0 - 0.45 * where_ * smoothstep(0.75, 0.95, groove);
		// The mouth: from the tip back and down toward the eye.
		float back_ = clamp((0.5 - at.z) / 0.2, 0.0, 1.0);
		float lip = -0.0175 + 0.012 * back_ * (1.0 - back_) * 2.0 - 0.032 * back_ * back_ * back_;
		float mouth = smoothstep(0.0026, 0.0009, abs(at.y - lip)) * step(0.3, at.z) * smoothstep(0.3, 0.315, at.z);
		c = mix(c, vec3(0.05, 0.07, 0.09), mouth * 0.9);
		float crust = barnacles(vec2(at.z, at.x + at.y * 0.7) * 95.0, 0.26) * smoothstep(0.34, 0.44, at.z) * smoothstep(0.495, 0.47, at.z);
		crust = max(crust, barnacles(vec2(at.z * 80.0, at.x * 80.0), 0.07) * step(0.02, at.y));
		c = mix(c, vec3(0.78, 0.76, 0.68), crust * 0.85);
	} else {
		// Fins and fluke are pale underneath and along the front edge.
		float under = smoothstep(0.1, -0.3, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
		float worn = smoothstep(0.35, 0.75, part.x + (mottle - 0.5) * 0.7);
		c = mix(c, belly * 0.92, max(under * 0.7, worn * (part.y < 1.5 ? 0.75 : 0.25)));
		c = mix(c, vec3(0.78, 0.76, 0.68), barnacles(at.xz * 100.0, 0.16) * worn * 0.8);
	}
	ALBEDO = c;
	ROUGHNESS = 0.34 + 0.2 * mottle;
	SPECULAR = 0.5;
	RIM = 0.25;
	RIM_TINT = 0.4;
}
