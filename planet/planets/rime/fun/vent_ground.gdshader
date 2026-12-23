shader_type spatial;
// [rime fun] The low mound round a warm vent (geysers.gd): snow outside, thawed and frozen again to
// blue glass near the mouth, dark and wet down in the throat. UV.x: 0 the throat .. 1 the foot.
render_mode diffuse_burley, specular_schlick_ggx, depth_draw_opaque;

uniform sampler2D snow_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 glass : source_color = vec3(0.4, 0.6, 0.7);
uniform vec3 deep : source_color = vec3(0.012, 0.05, 0.08);
uniform vec3 snow_tint : source_color = vec3(0.8, 0.86, 0.93);

varying vec3 lpos;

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

void vertex() {
	lpos = VERTEX;
}

void fragment() {
	vec2 p = lpos.xz;
	float n = vnoise(p * 3.1 + 7.0);
	float fine = vnoise(p * 11.0);
	float r = UV.x + (n - 0.5) * 0.16;
	float melt = 1.0 - smoothstep(0.52, 0.76, r);      // glass inside, snow outside
	float throat = 1.0 - smoothstep(0.17, 0.33, UV.x);
	// Tongues of meltwater ran outward and froze.
	float run = smoothstep(0.55, 0.8, vnoise(p / max(length(p), 0.05) * 4.3 + UV.x * 0.7 + 20.0));
	melt = max(melt, run * (1.0 - smoothstep(0.66, 0.92, UV.x)) * 0.8);
	vec3 ice = mix(glass, vec3(0.74, 0.88, 0.95), smoothstep(0.42, 0.75, r) * 0.7 + fine * 0.12);
	ice = mix(ice, deep, throat);
	vec3 snow = texture(snow_tex, p * 0.25).rgb * snow_tint;
	ALBEDO = mix(snow, ice, melt) * (0.93 + 0.07 * fine);
	ROUGHNESS = mix(0.8, mix(0.24, 0.1, throat), melt);
	SPECULAR = mix(0.3, 0.55, melt);
	EMISSION = glass * 0.035 * melt * (1.0 - throat);
	ALPHA = 1.0 - smoothstep(0.72, 1.0, UV.x + (n - 0.5) * 0.3 + (fine - 0.5) * 0.1);
}
