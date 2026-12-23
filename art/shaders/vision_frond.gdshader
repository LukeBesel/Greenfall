shader_type spatial;
// Leaves of the visions: tree-fern crowns, ferns on the ground and the kelp of the warm sea.
// COLOR: r how far it bends, g occlusion, b its own phase, a 0 stem .. 1 leaf.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/vision_noise.gdshaderinc"
uniform vec3 leaf : source_color = vec3(0.2, 0.35, 0.12);
uniform vec3 leaf_b : source_color = vec3(0.35, 0.42, 0.14);
uniform vec3 stem : source_color = vec3(0.2, 0.14, 0.09);
uniform float sway = 0.25;
uniform float sway_hz = 0.12;
uniform float glow = 0.5;       // light through the leaf
uniform float caustics = 0.0;
uniform float shine = 0.3;
varying vec3 wp;
varying float rnd;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	rnd = fract(sin(dot(o.xz, vec2(12.9, 78.2))) * 437.5);
	float t = TIME * sway_hz * 6.283;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float a = sin(t + o.x * 0.12 + o.z * 0.07 + COLOR.b * 4.0) + 0.5 * sin(t * 1.9 + COLOR.b * 11.0 + rnd * 6.0);
	float b = cos(t * 0.8 + o.z * 0.13 + COLOR.b * 5.0);
	w.x += a * sway * COLOR.r;
	w.z += b * sway * 0.6 * COLOR.r;
	w.y -= abs(a) * sway * 0.18 * COLOR.r;
	wp = w;
	// An instance with no size has no inverse: its corners would be NaN.
	VERTEX = abs(determinant(mat3(MODEL_MATRIX))) > 1e-18 ? (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz : vec3(0.0);
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec3 c = mix(stem, mix(leaf, leaf_b, clamp(COLOR.b * 0.6 + rnd * 0.5, 0.0, 1.0)), COLOR.a);
	c *= 0.75 + 0.5 * vn3(wp * mix(9.0, 2.0, COLOR.a));
	ALBEDO = c * mix(0.35, 1.0, COLOR.g);
	ROUGHNESS = 0.62;
	SPECULAR = shine;
	BACKLIGHT = c * glow * COLOR.a;
	if (caustics > 0.0) {
		EMISSION = c * vcaustic(wp.xz * 0.8, TIME * 0.7) * caustics;
	}
}
