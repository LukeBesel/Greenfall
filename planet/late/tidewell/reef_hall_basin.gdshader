shader_type spatial;
// [late works] The shallow basin round the Reef Hall and its touch pools: clear turquoise over pale sand, small slow
// ripples. By night nets of light move over the bottom. UV.x 1 at the shore.
render_mode specular_schlick_ggx, shadows_disabled;

uniform float night = 0.0;
uniform float lit = 1.0;
uniform vec3 deep : source_color = vec3(0.05, 0.42, 0.45);
uniform vec3 shallow : source_color = vec3(0.5, 0.78, 0.68);
varying vec3 lp;
float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }
// Slow nets of light, as at the bottom of a pool.
float ripple(vec2 p, float t) {
	mat3 m = mat3(vec3(-2, -1, 2), vec3(3, -2, 1), vec3(1, 2, 2));
	vec3 a = m * vec3(p, t) * 0.5;
	vec3 b = m * a * 0.4;
	vec3 c = m * b * 0.3;
	float d = min(min(length(0.5 - fract(a)), length(0.5 - fract(b))), length(0.5 - fract(c)));
	return min(pow(d, 6.0) * 22.0, 1.6);
}

void vertex() { lp = VERTEX; }

void fragment() {
	vec2 p = lp.xz;
	float t = TIME;
	vec2 sl = (vec2(vn(p * 1.7 + t * 0.16), vn(p * 1.9 - t * 0.14 + 7.0)) - 0.5) * 0.1 + (vec2(vn(p * 5.3 - t * 0.3), vn(p * 5.9 + t * 0.26)) - 0.5) * 0.05;
	float r = ripple(p * 0.42 + sl * 0.7, t * 0.1);
	float shore = smoothstep(0.25, 1.0, UV.x + (vn(p * 1.3) - 0.5) * 0.25);
	vec3 c = mix(deep, shallow, 0.18 + 0.62 * shore);
	c = mix(c, deep * 0.6, smoothstep(0.55, 0.85, vn(p * 0.55 + 3.0)) * 0.4 * (1.0 - shore));
	c += r * 0.11 * vec3(0.8, 1.0, 0.9) * (1.0 - night);
	ALBEDO = c * 0.62;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(sl.x, 1.0, sl.y, 0.0)).xyz);
	ROUGHNESS = 0.06;
	SPECULAR = 0.5;
	EMISSION = c * mix(0.08, 0.16, night) + vec3(0.1, 0.72, 0.7) * night * lit * (0.09 + r * 0.6);
}
