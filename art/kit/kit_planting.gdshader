shader_type spatial;
// [kit] A bed of leaves on a roof, a wall or a chimney: a plain shell (KitMat key "planting") cut out
// leaf by leaf, with the same leaves as Verdance's ivy. No UVs: the face's own direction picks the
// plane, so it works on boxes and on round shells.
//   COLOR.r  1 at the outline of the bed, 0 a little way in (the edge is ragged there)
//   COLOR.b  seed of the part
render_mode diffuse_burley, cull_disabled;

varying vec3 lp;
varying vec3 ln;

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

#include "res://art/shaders/ivy_leaves.gdshaderinc"

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

void fragment() {
	vec3 a = abs(ln);
	vec2 p = a.y > max(a.x, a.z) ? lp.xz : (a.x > a.z ? lp.zy : lp.xy);
	p += COLOR.b * 53.0;
	vec2 pixel = fwidth(p);
	float detail = 1.0 - smoothstep(0.03, 0.12, max(pixel.x, pixel.y));
	float body = vnoise(p * 1.1) * 0.6 + vnoise(p * 3.7) * 0.4;
	vec3 lf = vec3(0.3, 0.5, 0.0);
	if (detail > 0.0) {
		lf = ivy_leaf(p * 7.0);
	}
	float cut = body + 0.62 - COLOR.r * 0.95 + (0.33 - lf.x) * 1.3 * detail;
	if (cut < 0.5) {
		discard;
	}
	float far_tone = mix(vnoise(p * 6.0), lf.y, detail);
	vec3 c = ivy_colour(lf, detail, 0.12 * vnoise(p * 0.3 + 9.0));
	c = mix(c * 1.5, c * 2.3, body) * (0.75 + 0.5 * far_tone);
	// Leaves lie every way, so each catches the light a little differently.
	vec3 lean = vec3(lf.y, fract(lf.y * 7.3), fract(lf.y * 19.1)) - 0.5;
	NORMAL = normalize(NORMAL + lean * 0.8 * detail);
	ALBEDO = c;
	ROUGHNESS = 0.68;
	SPECULAR = 0.3;
	BACKLIGHT = c * 0.4;
}
