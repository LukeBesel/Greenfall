shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;
// [planet-rime] A beam of light through cold air (night_props.gd beam()). One band that turns about its
// own axis to face the eye, and under it the light it lets fall on the ice (COLOR.r = 1). The mesh is
// one metre long; the node's z scale is the beam's length. Ice crystals drift through it.

uniform vec3 tint : source_color = vec3(1.0, 0.8, 0.52);
uniform float power = 0.5;
uniform float half_w = 0.36;
uniform float veil = 0.64;       // how much of what lies behind it the light hides: it must show on pale ice too
uniform float pool_w = 1.0;
uniform float pool = 0.16;
uniform float beads = 0.0;
instance uniform float fade = 1.0;

varying float len;
varying float is_pool;

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	vec3 axis = MODEL_MATRIX[2].xyz;
	len = max(length(axis), 0.001);
	axis /= len;
	is_pool = COLOR.r;
	vec3 side = normalize(MODEL_MATRIX[0].xyz) * pool_w;
	if (COLOR.r < 0.5) {
		vec3 across = cross(axis, CAMERA_POSITION_WORLD - VERTEX);
		side = across / max(length(across), 0.001) * half_w;
	}
	VERTEX += side * (UV.x * 2.0 - 1.0);
}

// Crystals: one bright speck here and there in a grid that drifts along and slowly up.
float specks(vec2 p, float size, float seed) {
	vec2 cell = floor(p);
	vec2 f = fract(p) - 0.5;
	float r = h21(cell + seed);
	vec2 at = (vec2(h21(cell + seed + 3.1), h21(cell + seed + 7.7)) - 0.5) * 0.6;
	float tw = 0.5 + 0.5 * sin(TIME * (0.6 + r) + r * 40.0);
	return (1.0 - smoothstep(size * 0.2, size, length(f - at))) * step(0.72, r) * tw;
}

void fragment() {
	float u = UV.x * 2.0 - 1.0;
	float z = UV.y * len;
	float ends = smoothstep(0.0, 0.35, z) * smoothstep(0.0, 0.35, len - z);
	float bead = 1.0;
	if (beads > 0.0) {
		float b = fract(z / 1.1 - TIME * 0.22) - 0.5;
		bead = mix(1.0, 0.42 + 1.25 * exp(-b * b * 34.0), beads);
	}
	if (is_pool > 0.5) {
		float g = max(0.0, exp(-u * u * 4.5) - 0.012);
		ALBEDO = tint * g * ends * pool * mix(1.0, bead, 0.6) * (0.75 + 0.5 * vn(vec2(u * 3.0, z * 1.4))) * fade;
		ALPHA = clamp(g * ends * pool * 0.5 * fade, 0.0, 1.0);
	} else {
		float soft = max(0.0, exp(-u * u * 5.0) - 0.0068);
		float core = exp(-u * u * 24.0);
		float haze = 0.62 + 0.55 * vn(vec2(u * 2.2 + TIME * 0.05, z * 0.9 - TIME * 0.16)) * (0.6 + 0.6 * vn(vec2(u * 5.0, z * 3.1 - TIME * 0.24)));
		float dust = specks(vec2(u * 3.0 + z * 0.1, z * 8.0 - TIME * 0.35), 0.2, 1.0) + 0.7 * specks(vec2(u * 5.0 - TIME * 0.06, z * 13.0 - TIME * 0.7), 0.22, 9.0);
		vec3 c = tint * (soft * 0.5 * haze + core * 0.42) + mix(tint, vec3(1.0), 0.5) * dust * soft * 1.3;
		ALBEDO = c * bead * ends * power * fade;
		ALPHA = clamp((soft * 0.45 * haze + core * 0.5) * bead * ends * veil * fade, 0.0, 0.85);
	}
}
