shader_type spatial;
// A ring of soot on a torus: thick in the middle, soft at its edge, rolling round itself.
render_mode blend_mix, depth_draw_never, cull_back, unshaded;
uniform float thick = 1.0;
varying vec2 at;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 4375.5);
}

float smoke(vec2 p, vec2 wrap) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	vec2 j = mod(i + 1.0, wrap);
	i = mod(i, wrap);
	return mix(mix(hash(i), hash(vec2(j.x, i.y)), f.x), mix(hash(vec2(i.x, j.y)), hash(j), f.x), f.y);
}

void vertex() {
	at = UV;
}

void fragment() {
	float edge = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec2 p = vec2(at.x * 40.0, at.y * 6.0 - TIME * 0.7);
	float n = 0.6 * smoke(p, vec2(40.0, 6.0)) + 0.4 * smoke(p * 2.0, vec2(80.0, 12.0));
	ALBEDO = mix(vec3(0.05, 0.043, 0.04), vec3(0.15, 0.125, 0.115), n);
	ALPHA = smoothstep(0.12, 0.85, edge) * mix(0.62, 1.0, n) * 0.9 * thick;
}
