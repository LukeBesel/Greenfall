shader_type spatial;
// The dark hole under the Borehole's headframe, as seen from the yard: a flat lid whose every pixel looks
// on into a round shaft. The planet's snow lies under it, whole.
render_mode diffuse_burley, specular_disabled, shadows_disabled;
uniform float radius = 5.6;
uniform float lamp_depth = 3.0;
uniform float lamp_k = 1.0;
uniform float warm = 0.0;
uniform vec3 lamp_rope = vec3(0.0);

varying vec3 at;
varying vec3 from;

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	at = VERTEX;
	from = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

float rope(vec2 c, vec2 o, vec2 d, float far_t) {
	float t = dot(c - o, d) / max(dot(d, d), 1e-5);
	float w = length(o + d * t - c);
	return (1.0 - smoothstep(0.045, 0.075, w)) * step(0.0, t) * step(t, far_t);
}

void fragment() {
	vec3 d = normalize(at - from);
	float a = max(dot(d.xz, d.xz), 1e-5);
	float b = dot(at.xz, d.xz);
	float t = (-b + sqrt(max(b * b - a * (dot(at.xz, at.xz) - radius * radius), 0.0))) / a;
	vec3 w = at + d * t;
	float depth = at.y - w.y;
	float ang = atan(w.x, w.z);
	float n = vn(vec2(ang * 9.0, depth * 0.8));
	float band = 0.5 + 0.5 * sin(depth * 2.3 + n * 2.0);
	vec3 ice = mix(vec3(0.16, 0.36, 0.52), vec3(0.50, 0.68, 0.80), band * 0.6 + n * 0.3);
	vec3 col = mix(vec3(0.13, 0.14, 0.155) * (0.7 + 0.5 * n) * (1.0 - 0.6 * smoothstep(0.46, 0.49, abs(fract(ang * 18.0 / 6.2832) - 0.5))), ice, smoothstep(1.1, 1.5, depth + n * 0.3));
	float light = exp(-depth * 0.42);
	vec3 glow = ice * vec3(1.0, 0.70, 0.38) * exp(-pow((depth - lamp_depth) / 2.6, 2.0)) * exp(-lamp_depth * 0.045) * 0.9 * lamp_k;
	glow += vec3(1.0, 0.44, 0.16) * warm * (0.30 + 1.9 * smoothstep(1.0, 16.0, depth)) * (0.75 + 0.5 * n);
	float r = max(max(rope(vec2(1.1, -1.65), at.xz, d.xz, t), rope(vec2(-1.1, -1.65), at.xz, d.xz, t)), rope(lamp_rope.xz, at.xz, d.xz, t));
	ALBEDO = mix(col * light * (1.0 - 0.65 * warm), vec3(0.012), r);
	EMISSION = glow * (1.0 - r * 0.85);
	ROUGHNESS = 1.0;
}
