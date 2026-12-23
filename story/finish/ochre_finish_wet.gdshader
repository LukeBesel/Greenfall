shader_type spatial;
// [ochre-finish] The dry pool bed at Spring Terraces before the water shows: the ground darkens
// from the middle out (`grow`) and beads with water. A flat square over the bed; `pool` fades it
// away where the pool's own water has covered it.
render_mode depth_draw_never, shadows_disabled;

uniform float grow = 0.0;
uniform float pool = 0.0;
uniform float radius = 11.2;

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }

void fragment() {
	vec2 p = (UV - 0.5) * 32.0;  // metres from the middle (the mesh is 32 m across)
	float r = length(p);
	float rag = (vn(p * 0.55) - 0.5) * 2.6 + (vn(p * 2.1) - 0.5) * 0.8;
	float reach = grow * (radius + 1.5);
	float damp = (1.0 - smoothstep(reach - 2.2, reach, r + rag)) * step(0.001, grow);
	damp *= 1.0 - smoothstep(radius - 0.6, radius + 0.4, r);
	// Beads: small round drops, more of them toward the middle and as the patch grows.
	vec2 cell = floor(p * 7.0);
	vec2 f = fract(p * 7.0) - 0.5;
	vec2 jit = vec2(h21(cell), h21(cell + 7.7)) - 0.5;
	float drop = 1.0 - smoothstep(0.1, 0.2, length(f - jit * 0.5));
	float chance = step(1.0 - 0.55 * grow * (1.0 - r / (radius + 2.0)), h21(cell + 3.1));
	float bead = drop * chance * damp;
	// Seep: glossy water gathering in the lowest middle before the pool's own surface takes over.
	float seep = (1.0 - smoothstep(reach * 0.25, reach * 0.55, r + rag * 0.6)) * smoothstep(0.35, 1.0, grow);
	float water = max(bead, seep);
	ALBEDO = mix(vec3(0.17, 0.1, 0.065), vec3(0.1, 0.2, 0.22), water);
	ROUGHNESS = mix(0.9, 0.04, water);
	SPECULAR = mix(0.15, 0.8, water);
	ALPHA = damp * mix(0.8, 0.92, water) * (1.0 - smoothstep(0.75, 1.0, pool));
}
