shader_type spatial;
// Chalk on tarred boards (bells_props.gd): the drawing's own shape, broken up where the wood's grain
// did not take the chalk. A little light of its own, so the signs can be read at night.
render_mode blend_mix, depth_draw_never, cull_back, diffuse_lambert, specular_disabled;

uniform sampler2D drawing : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float own_light = 0.22;
varying vec2 at;

float h21(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1130));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	at = VERTEX.xy;
}

void fragment() {
	// Finer than a pixel the grain would only flicker: it fades to its mean with distance.
	float seen = 1.0 - smoothstep(0.25, 0.9, max(fwidth(at.x), fwidth(at.y)) * 70.0);
	float grain = mix(0.55, vn(at * vec2(150.0, 55.0)) * 0.6 + vn(at * vec2(60.0, 150.0)) * 0.4, seen);
	float a = texture(drawing, UV).a * COLOR.a * smoothstep(0.12, 0.5, grain);
	ALBEDO = COLOR.rgb;
	EMISSION = COLOR.rgb * own_light;
	ROUGHNESS = 1.0;
	ALPHA = a;
}
