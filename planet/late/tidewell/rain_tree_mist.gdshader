shader_type spatial;
// [late] Soft banks of mist, quads that face the eye. UV over the quad; the instance's own place seeds it.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, unshaded;

uniform float night = 0.0;
uniform float amount = 0.36;
uniform vec3 day : source_color = vec3(0.90, 0.96, 0.98);
uniform vec3 glow : source_color = vec3(0.16, 0.60, 0.54);
varying float own;

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	own = fract(dot(at, vec3(0.31, 0.17, 0.23)));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float t = TIME * 0.05;
	float n = vn(p * 1.4 + own * 30.0 + vec2(t, t * 1.6)) * 0.6 + vn(p * 3.1 + own * 50.0 - vec2(t * 1.7, -t * 2.1)) * 0.4;
	float near = smoothstep(2.0, 9.0, -VERTEX.z);
	ALPHA = clamp(smoothstep(1.0, 0.1, r) * smoothstep(0.2, 0.8, n) * amount * near, 0.0, 1.0);
	ALBEDO = mix(day, glow, night) * mix(1.0, 0.75, night);
}
