shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// [planet-rime] Old brass that hands keep bright (night_props.gd): worn light on the edges (COLOR.r),
// brown in the hollows and near the ice (COLOR.g), a breath of green where wet lies.

uniform vec3 bright : source_color = vec3(0.88, 0.6, 0.27);
uniform vec3 dull : source_color = vec3(0.42, 0.27, 0.13);
uniform vec3 green : source_color = vec3(0.26, 0.4, 0.33);

varying vec3 op;

float h31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float vn(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	op = VERTEX;
}

void fragment() {
	float big = vn(op * 8.0);
	float fine = vn(op * 31.0);
	float brushed = vn(op * vec3(60.0, 210.0, 60.0));
	float near = 1.0 - smoothstep(0.002, 0.008, length(fwidth(op)));
	float shine = clamp(0.42 + 0.5 * COLOR.r + 0.26 * (big - 0.5) + 0.22 * (fine - 0.5), 0.0, 1.0) * mix(0.55, 1.0, COLOR.g);
	vec3 col = mix(dull, bright, shine);
	float wet = smoothstep(0.62, 0.85, big * 0.6 + fine * 0.5) * (1.0 - COLOR.r) * 0.3;
	col = mix(col, green, wet);
	ALBEDO = col * (0.9 + 0.16 * brushed * near);
	METALLIC = 0.45 * (1.0 - wet);
	ROUGHNESS = mix(0.62, 0.34, shine) + 0.1 * brushed * near;
	SPECULAR = 0.5;
}
