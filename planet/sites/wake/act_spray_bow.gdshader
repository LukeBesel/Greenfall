shader_type spatial;
// A small faint rainbow in the mist (act_spray.gd), there only as a real one would be: the sun low
// and behind whoever looks. Nothing of it is seen from the other side or at noon.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://planet/sites/wake/act_spray.gdshaderinc"

uniform float mist = 0.0;
varying float lit;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 up = normalize(MODEL_MATRIX[1].xyz);
	vec3 to = normalize(at - CAMERA_POSITION_WORLD);
	vec3 side = normalize(cross(to, up));
	vec3 w = at + side * VERTEX.x + up * VERTEX.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
	float high = dot(sun_dir, up);
	lit = smoothstep(0.3, 0.8, dot(to, -sun_dir)) * smoothstep(0.02, 0.12, high) * smoothstep(0.74, 0.6, high) * sun_vis * mist;
}

void fragment() {
	vec2 q = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float r = length(q);
	float x = (r - 0.74) / 0.2;  // 0 violet inside .. 1 red outside
	float band = smoothstep(0.0, 0.3, x) * smoothstep(1.0, 0.7, x);
	vec3 c = clamp(vec3(1.5 - abs(x - 0.95) * 3.6, 1.25 - abs(x - 0.56) * 3.8, 1.35 - abs(x - 0.2) * 3.6), 0.0, 1.0);
	c.r += 0.4 * smoothstep(0.22, 0.05, x);
	float broken = 0.45 + 0.55 * vn(q * 3.0 + vec2(0.0, t * 0.35));
	ALBEDO = c * mix(vec3(1.0), sun_col, 0.4);
	ALPHA = band * broken * smoothstep(0.0, 0.3, q.y) * lit * 0.2;
}
