shader_type spatial;
// The drying nets of the salt yard (fun_yard_props.gd): knotted cord in diamonds, UV in metres.
// torn: 1 = big holes and a frayed foot, 0 = mended, the darned places in the menders' red twine.
render_mode cull_disabled, diffuse_burley, depth_draw_opaque;

uniform vec3 cord : source_color = vec3(0.2, 0.4, 0.38);
uniform vec3 faded : source_color = vec3(0.5, 0.46, 0.34);
uniform vec3 darn : source_color = vec3(0.72, 0.2, 0.11);
uniform float torn = 1.0;
uniform float mesh_m = 0.13;
uniform float foot_m = 1.5;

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

void fragment() {
	vec2 q = vec2(UV.x + UV.y, UV.x - UV.y) / (mesh_m * 1.414);
	q += (vec2(vnoise(q * 0.4), vnoise(q * 0.4 + 9.0)) - 0.5) * 0.7;
	vec2 g = abs(fract(q) - 0.5);
	float line = 0.5 - max(g.x, g.y);
	float knot = 0.5 - min(g.x, g.y);
	// Far off the cords are thinner than a pixel: keep them a pixel wide, and fewer of them.
	float px = fwidth(q.x) + fwidth(q.y);
	float wide = clamp(0.055 + px * 0.16, 0.055, 0.17);
	float hole = vnoise(UV * 1.5 + 3.7);
	bool gone = hole > 0.66 || UV.y > foot_m - 0.55 * vnoise(vec2(UV.x * 3.0, 1.0));
	if (!(line < wide || (line < wide * 1.7 && knot > 0.42)) || (torn > 0.5 && gone)) {
		discard;
	}
	bool fixed_here = torn < 0.5 && hole > 0.7;
	ALBEDO = mix(cord, faded, vnoise(UV * 2.0 + 2.0) * mix(0.35, 0.9, torn)) * (0.75 + 0.4 * vnoise(q * 3.0));
	if (fixed_here) {
		ALBEDO = darn * (0.8 + 0.3 * vnoise(q * 3.0));
	}
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
}
