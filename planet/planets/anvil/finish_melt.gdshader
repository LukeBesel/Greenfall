shader_type spatial;
// [anvil-finish] Molten metal seen in the round (finish_scene.gd): the furnace's tap hole and the
// stream that falls from it. A hot core where the surface faces the camera, falling off to dull
// red at the rim, so a glowing mouth reads as depth and not as a flat disc. `heat` 0..1.
render_mode diffuse_burley, specular_schlick_ggx;

uniform float heat = 1.0;
uniform float clock = 0.0;
uniform float flow = 0.0;       // UV.y scroll (the stream), m/s
uniform float core_pow = 2.2;   // how tight the hot core is
uniform float glow = 1.6;
uniform vec3 cold_col = vec3(0.045, 0.036, 0.034);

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

vec3 ramp(float t) {
	vec3 c = mix(vec3(0.0), vec3(0.5, 0.025, 0.0), smoothstep(0.06, 0.38, t));
	c = mix(c, vec3(1.0, 0.2, 0.02), smoothstep(0.3, 0.62, t));
	c = mix(c, vec3(1.0, 0.52, 0.09), smoothstep(0.58, 0.84, t));
	return mix(c, vec3(1.0, 0.86, 0.5), smoothstep(0.84, 1.12, t));
}

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float n = vn(vec2(UV.x * 9.0, UV.y * 5.0 - clock * flow)) * 0.6 + vn(UV * 21.0 + vec2(0.0, -clock * flow * 1.7)) * 0.4;
	float temp = heat * (0.36 + 0.78 * pow(facing, core_pow)) * (0.86 + 0.28 * n);
	ALBEDO = mix(cold_col * (0.7 + 0.6 * n), vec3(0.1, 0.03, 0.015), heat);
	ROUGHNESS = mix(0.9, 0.35, heat);
	EMISSION = ramp(temp) * glow * (1.0 + 0.8 * smoothstep(0.8, 1.1, temp));
}
