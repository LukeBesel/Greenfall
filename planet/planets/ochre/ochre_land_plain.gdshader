shader_type spatial;
render_mode cull_disabled;
// [ochre-land] Bone, dead wood and dry scrub between Ochre's bases: the colour is in CUSTOM0, a
// little mottled. Scrub moves in the wind (COLOR.r: how far up the blade).
// Also the cactus flowers (OchreLandBlooms): bloom = 1. Per flower (MultiMesh custom data): x = the
// second it begins to open, below 0 = open; yzw = its petals' colour, which takes the place of the
// mesh's where CUSTOM0.a is 1. COLOR.r: 0 at the heart, 1 at a petal's tip.
uniform float sway = 0.0;
uniform float bloom = 0.0;
uniform float now = 0.0;     // seconds
uniform float awake = 1.0;   // 1 by day, less at night: the petals fold a little
const float OPEN_S = 5.0;    // as OchreLandBlooms.OPEN_S
varying vec3 op;
varying vec3 col;
varying float up;

// All colour here is mixed as it is seen (sRGB). The desktop renderer hands pictures over linear and
// wants linear back; the compatibility one works in sRGB throughout.
vec3 seen(vec3 c, bool srgb) {
	return srgb ? c : pow(max(c, vec3(0.0)), vec3(1.0 / 2.2));
}

vec3 out_as(vec3 c, bool srgb) {
	return srgb ? c : pow(max(c, vec3(0.0)), vec3(2.2));
}

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

void vertex() {
	op = VERTEX;
	col = CUSTOM0.rgb * (0.8 + 0.4 * COLOR.b);
	up = COLOR.r;
	vec3 at = MODEL_MATRIX[3].xyz;
	if (bloom > 0.5) {
		float o = INSTANCE_CUSTOM.x < 0.0 ? 1.0 : smoothstep(0.0, 1.0, (now - INSTANCE_CUSTOM.x) / OPEN_S);
		float fold = 1.0 - o * awake;
		VERTEX.y += length(VERTEX.xz) * 0.95 * fold;
		VERTEX.xz *= 1.0 - 0.78 * fold;
		VERTEX *= mix(0.3, 1.0, smoothstep(0.0, 0.6, o));
		col = mix(CUSTOM0.rgb, INSTANCE_CUSTOM.yzw * mix(0.72, 1.04, up), CUSTOM0.a);
	}
	float t = TIME * 1.7 + dot(at, vec3(0.21, 0.13, 0.17)) + VERTEX.x * 0.8;
	VERTEX.x += (sin(t) + 0.5 * sin(t * 2.3)) * 0.045 * sway * up;
	VERTEX.z += cos(t * 0.8) * 0.03 * sway * up;
}

void fragment() {
	float m = hash(floor(op.xy * 23.0) + floor(op.z * 23.0));
	ALBEDO = out_as(col * (0.9 + 0.2 * m) * (sway > 0.0 ? mix(0.6, 1.1, up) : 1.0), OUTPUT_IS_SRGB);
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
