shader_type spatial;
// Corran's old net on the whale (whale.gd): cords in diamonds, torn; COLOR.r = 1 on its floats and
// edge ropes, which are solid. It bends with the body.
render_mode cull_disabled, diffuse_burley;

#include "whale_bend.gdshaderinc"

uniform vec3 cord : source_color = vec3(0.27, 0.42, 0.36);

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

void vertex() {
	whale_bend(VERTEX, NORMAL, CUSTOM0);
}

void fragment() {
	if (COLOR.r > 0.5) {
		ALBEDO = COLOR.g > 0.5 ? vec3(0.8, 0.27, 0.07) : vec3(0.36, 0.29, 0.16);
		ROUGHNESS = 0.7;
	} else {
		vec2 q = vec2(UV.x + UV.y, UV.x - UV.y);
		q += (vec2(vnoise(q * 0.4), vnoise(q * 0.4 + 9.0)) - 0.5) * 1.1;
		vec2 g = 0.5 - abs(fract(q) - 0.5);
		bool cord_here = min(g.x, g.y) < 0.085 || max(g.x, g.y) < 0.17;
		float torn = vnoise(UV * 0.42 + 3.7);
		if (!cord_here || torn > 0.76) { discard; }
		ALBEDO = cord * (0.6 + 0.8 * vnoise(q * 2.0));
		ROUGHNESS = 0.9;
	}
	SPECULAR = 0.2;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
}
