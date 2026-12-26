shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// A coat of dust that slides off from the top (wipe 0 to 1), with a ragged lower edge. UV y 0 is the top.

uniform float wipe : hint_range(0.0, 1.0) = 0.0;
uniform vec3 dust : source_color = vec3(0.72, 0.5, 0.31);

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	float n = noise(vec2(UV.x * 9.0, UV.y * 3.0)) * 0.7 + noise(UV * vec2(34.0, 13.0)) * 0.3;
	float edge = wipe * 1.5 - n * 0.42;
	ALBEDO = dust * (0.82 + 0.3 * n);
	ALPHA = smoothstep(edge - 0.02, edge + 0.05, UV.y) * 0.96;
	ROUGHNESS = 1.0;
	SPECULAR = 0.05;
}
