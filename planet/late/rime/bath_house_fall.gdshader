shader_type spatial;
// [late works] The warm waterfall: a smooth sheet that breaks into strands. UV.x across (0..1), UV.y metres down.
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx, shadows_disabled;

uniform float night = 0.0;

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }

void fragment() {
	float down = UV.y;
	float x = UV.x * 9.0;
	float run = sqrt(down + 0.3) * 3.2 - TIME * 1.5;
	float strand = vn(vec2(x * 1.6, run * 0.8)) * 0.6 + vn(vec2(x * 5.0, run * 1.7)) * 0.4;
	float open = smoothstep(0.2, 2.6, down);
	float side = smoothstep(0.0, 0.07, UV.x) * smoothstep(1.0, 0.93, UV.x);
	vec3 c = mix(vec3(0.2, 0.62, 0.62), vec3(0.88, 0.97, 0.97), smoothstep(0.35, 0.8, strand + open * 0.2));
	ALBEDO = c * 0.85;
	ROUGHNESS = 0.15;
	SPECULAR = 0.5;
	EMISSION = c * mix(0.08, 0.5, night) * mix(vec3(1.0), vec3(0.75, 1.0, 0.95), night);
	ALPHA = side * mix(0.8, smoothstep(0.25, 0.62, strand) * 0.9, open);
}
