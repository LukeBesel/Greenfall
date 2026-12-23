shader_type spatial;
// A ghost net hung over a coral head (island_job_props.gd): knotted cords in diamonds, laid out on
// the dome's own UV so that they keep their size anywhere on the globe; torn holes, a frayed edge.
render_mode cull_disabled, diffuse_burley, depth_draw_opaque;

uniform vec3 cord : source_color = vec3(0.24, 0.42, 0.36);
uniform vec3 faded : source_color = vec3(0.62, 0.58, 0.44);
uniform float meshes = 15.0;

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
	vec2 p = (UV - 0.5) * 2.0;
	vec2 q = vec2(p.x + p.y, p.x - p.y) * meshes * 0.6;
	q += (vec2(vnoise(q * 0.45), vnoise(q * 0.45 + 9.0)) - 0.5) * 1.3;
	vec2 g = abs(fract(q) - 0.5);
	float line = 0.5 - max(g.x, g.y);
	float knot = 0.5 - min(g.x, g.y);
	float torn = smoothstep(0.7, 0.78, vnoise(p * 3.1 + 4.0));
	float edge = length(p) + (vnoise(p * 6.0) - 0.5) * 0.3;
	bool cord_here = line < 0.09 || knot < 0.13;
	if (!cord_here || torn > 0.5 || edge > 0.86) { discard; }
	ALBEDO = mix(cord, faded, vnoise(p * 5.0 + 2.0)) * (0.75 + 0.4 * vnoise(q * 3.0));
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
}
