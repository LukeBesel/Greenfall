shader_type spatial;
// [late works] Clear water where the melt once ran. UV: metres across and along the flow, UV2.x: how fast
// (0 still, 1 the pouring channel), UV2.y: 1 at the rim, COLOR.r: 1 where it falls and turns white.
render_mode specular_schlick_ggx, shadows_disabled, cull_disabled;

uniform float night = 0.0;
uniform vec3 deep : source_color = vec3(0.05, 0.17, 0.17);
uniform vec3 shallow : source_color = vec3(0.22, 0.4, 0.38);

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }

void fragment() {
	float v = UV2.x;
	float t = TIME * mix(0.12, 2.4, v);
	vec2 p = UV;
	float r1 = vn(vec2(p.x * 4.0, p.y * mix(3.0, 1.1, v) - t));
	float r2 = vn(vec2(p.x * 9.0 + 7.0, p.y * mix(6.0, 2.3, v) - t * 1.7));
	float rip = r1 * 0.6 + r2 * 0.4;
	float white = clamp(COLOR.r * (0.45 + 0.6 * smoothstep(0.35, 0.75, rip)) + v * smoothstep(0.6, 0.78, rip) * 0.6 + v * UV2.y * 0.3, 0.0, 1.0);
	vec3 c = mix(deep, shallow, 0.2 + 0.4 * rip + UV2.y * 0.3);
	c = mix(c, vec3(0.8, 0.9, 0.9), white);
	ALBEDO = c * 0.75;
	vec3 n = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(r1 - 0.5, 0.0, r2 - 0.5, 0.0)).xyz * mix(0.12, 0.4, v));
	NORMAL = n;
	ROUGHNESS = mix(0.05, 0.4, white);
	SPECULAR = 0.6;
	EMISSION = night * (c * vec3(0.5, 0.62, 0.6) * mix(0.35, 0.9, white) + vec3(1.0, 0.55, 0.22) * 0.32 * smoothstep(0.6, 0.85, vn(vec2(p.x * 1.4 + r2 * 0.5, p.y * 0.5 - t * 0.2))));
}
