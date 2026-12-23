shader_type spatial;
// [late works] The long pool: still and clear, slow ripples running out from the fountain, warm lamps in it by
// night. UV in metres from the fountain (y along the pool), UV2.x 1 at the rim.
render_mode specular_schlick_ggx, shadows_disabled;

uniform float night = 0.0;
uniform vec3 deep : source_color = vec3(0.02, 0.24, 0.24);
uniform vec3 shallow : source_color = vec3(0.2, 0.48, 0.42);

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }

void fragment() {
	vec2 p = UV;
	float r = length(p);
	float t = TIME;
	float ring = sin(r * 7.0 - t * 2.2) * exp(-r * 0.42);
	vec2 dir = p / max(r, 0.05);
	vec2 sl = dir * ring * 0.1;
	sl += (vec2(vn(p * 2.1 + t * 0.18), vn(p * 2.3 - t * 0.15 + 7.0)) - 0.5) * 0.07;
	float tile = 1.0 - smoothstep(0.0, 0.03, min(abs(fract(p.x * 2.5) - 0.5), abs(fract(p.y * 2.5) - 0.5)) / 2.5);
	vec3 c = mix(deep, shallow, UV2.x * 0.75 + 0.18 * vn(p * 1.4 + sl * 6.0));
	c *= 1.0 - tile * 0.16;
	ALBEDO = c * 0.55;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(sl.x, 1.0, sl.y, 0.0)).xyz);
	ROUGHNESS = 0.05;
	SPECULAR = 0.6;
	EMISSION = vec3(1.0, 0.58, 0.25) * night * (0.03 + 0.34 * smoothstep(0.55, 0.9, vn(vec2(p.x * 1.6 + sl.x * 9.0, p.y * 0.7 + sl.y * 5.0)))) + c * night * 0.35;
}
