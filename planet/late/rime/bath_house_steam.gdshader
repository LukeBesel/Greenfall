shader_type spatial;
// [late works] Steam: a few soft sheets that turn to the camera about the vertical, rising slowly. INSTANCE_CUSTOM:
// r its own number, g strength, b 1 for the chimney's plume.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float night = 0.0;
varying vec3 data;
varying float near;

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }

void vertex() {
	data = INSTANCE_CUSTOM.rgb;
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 up = normalize(MODEL_MATRIX[1].xyz);
	vec3 to = CAMERA_POSITION_WORLD - o;
	near = smoothstep(1.5, 5.0, length(to));
	vec3 side = normalize(cross(up, to));
	vec3 w = o + side * VERTEX.x * length(MODEL_MATRIX[0].xyz) + up * VERTEX.y * length(MODEL_MATRIX[1].xyz);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}

void fragment() {
	vec2 u = UV;
	float t = TIME * 0.06 + data.r * 13.0;
	vec2 q = vec2(u.x * 2.2 + data.r * 31.0, u.y * 1.7);
	q.x += (vn(vec2(u.y * 2.2 - t * 2.0, data.r * 9.0)) - 0.5) * mix(0.8, 0.5, data.b);
	float m = vn(q * vec2(1.6, 1.3) - vec2(0.0, t * 2.4)) * 0.6 + vn(q * vec2(3.7, 2.6) - vec2(t * 0.6, t * 3.8)) * 0.4;
	float half_w = mix(0.95, mix(0.3, 1.0, u.y), data.b);
	float across = 1.0 - smoothstep(0.1, 1.0, abs(u.x - 0.5) * 2.0 / half_w);
	float tall = smoothstep(0.0, mix(0.22, 0.03, data.b), u.y) * (1.0 - smoothstep(0.3, 1.0, u.y));
	ALBEDO = mix(vec3(0.86, 0.92, 0.96), mix(vec3(0.62, 0.66, 0.66), vec3(0.62, 0.45, 0.3), 0.45), night);
	ALPHA = smoothstep(0.24, 0.8, m) * across * tall * data.g * near * mix(1.0, 0.6, night);
}
