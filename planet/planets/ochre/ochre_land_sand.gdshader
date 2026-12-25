shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
// [ochre-land] Sand banked against things between Ochre's bases: the open ground's own colour, with
// a grain that thins out toward the drift's edge (COLOR.r is 1 on the heap and 0 at its rim), so no
// drift ends in a line.
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint = vec3(0.76, 0.82, 0.86);
varying vec3 wp;
varying float body;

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

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wp = VERTEX;
	body = COLOR.r;
}

void fragment() {
	vec2 p = wp.xz + wp.y * 0.35;
	vec3 t = seen(texture(tex, p * 0.22).rgb, OUTPUT_IS_SRGB);
	// Wind ripples, soft, on the heap only.
	float rip = sin((p.x * 0.8 + p.y * 0.6 + vnoise(p * 0.7) * 1.1) * 13.0) * 0.5 + 0.5;
	float near = 1.0 - smoothstep(0.02, 0.08, length(fwidth(p)));
	ALBEDO = out_as(t * tint * (0.96 + 0.08 * rip * near * body), OUTPUT_IS_SRGB);
	float grain = vnoise(p * 9.0) * 0.55 + vnoise(p * 2.3) * 0.45;
	ALPHA = smoothstep(0.0, 0.55, body * 1.5 - grain * 0.75);
	ROUGHNESS = 1.0;
	SPECULAR = 0.08;
}
