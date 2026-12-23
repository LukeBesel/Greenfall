shader_type spatial;
// [anvil-finish] Foundry casting sand in the ingot's mould (finish_scene.gd): dark, grainy, a
// little scorched round the hot metal (`scorch_r` metres from the mould's middle, in its own xz).
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 sand : source_color = vec3(0.2, 0.165, 0.135);
uniform vec3 scorch : source_color = vec3(0.045, 0.04, 0.038);
uniform float scorch_in = 0.16;
uniform float scorch_out = 0.56;
uniform float rough = 1.0;
uniform float metal_k = 0.0;
uniform float warm = 0.0;   // the metal's glow on the sand next to it

varying vec3 lp;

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
	lp = VERTEX;
}

void fragment() {
	vec2 gp = lp.xz + lp.yy * vec2(0.73, 1.31);  // so upright faces have grain too, not stripes
	float g = vn(gp * 70.0) * 0.5 + vn(gp * 190.0 + 3.0) * 0.5;
	float lump = vn(gp * 9.0 + 5.0);
	float r = length(lp.xz);
	float ring = smoothstep(scorch_in - 0.08, scorch_in, r) * (1.0 - smoothstep(scorch_out, scorch_out + 0.14 + lump * 0.1, r));
	vec3 c = sand * (0.7 + 0.5 * g) * (0.85 + 0.3 * lump);
	ALBEDO = mix(c, scorch * (0.7 + 0.6 * g), ring * 0.8);
	ROUGHNESS = clamp(rough + (g - 0.5) * 0.2, 0.0, 1.0);
	METALLIC = metal_k;
	SPECULAR = 0.35 * (1.0 - smoothstep(0.9, 1.0, rough));
	NORMAL_MAP = vec3(0.5 + (vn(gp * 150.0) - 0.5) * 0.5, 0.5 + (vn(gp * 150.0 + 20.0) - 0.5) * 0.5, 1.0);
	NORMAL_MAP_DEPTH = 0.8;
	EMISSION = vec3(1.0, 0.3, 0.06) * warm * ring * 0.35;
}
