shader_type spatial;
// [ochre-finish] A little spray where a fall lands (story/finish/ochre_finish_set.gd): one soft
// card per fall foot, facing the camera, shown once the water (`front`, metres along the stream)
// has reached it and settling as the fall thickens. INSTANCE_CUSTOM.r is the foot's metres along
// the stream, .g a seed. Calm: slow drifting mist, no bursts.
render_mode unshaded, depth_draw_never, shadows_disabled, cull_disabled;

uniform float front = 0.0;
uniform float time_s = 0.0;
uniform vec3 tint : source_color = vec3(0.93, 0.96, 1.0);
uniform float strength = 0.8;
varying float lit;
varying float seed;

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }

void vertex() {
	float behind = front - INSTANCE_CUSTOM.r;
	lit = smoothstep(-1.0, 3.0, behind) * mix(0.55, 1.0, smoothstep(3.0, 28.0, behind));
	seed = INSTANCE_CUSTOM.g;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX.z += 0.9;  // just in front of the fall's foot
}

void fragment() {
	vec2 q = UV - vec2(0.5, 0.72);  // the thick of it sits low, at the foot
	float body = exp(-(q.x * q.x * 9.0 + q.y * q.y * 26.0));
	float plume = exp(-(q.x * q.x * 30.0)) * smoothstep(0.75, 0.2, UV.y) * smoothstep(0.0, 0.25, UV.y) * 0.45;
	float n = vn(vec2(UV.x * 5.0 + seed, UV.y * 4.0 + time_s * 0.9 + seed)) * 0.6 + vn(vec2(UV.x * 11.0 - seed, UV.y * 9.0 + time_s * 1.7)) * 0.4;
	float a = (body + plume) * smoothstep(0.25, 0.8, n + body * 0.5);
	ALBEDO = tint;
	ALPHA = clamp(a * strength * lit, 0.0, 0.8);
}
