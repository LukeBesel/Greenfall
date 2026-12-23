shader_type spatial;
// The flame over the cupola's mouth (cast_props.gd): one card that turns about its own upright to face
// the camera. UV.y 0 = foot. Rises slowly and never blinks: its size and colour come from `heat`.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://planet/planets/anvil/cast_lib.gdshaderinc"

uniform float heat = 0.6;
uniform float seed = 0.0;

void vertex() {
	vec3 cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec2 to = normalize(cam.xz + vec2(1e-4));
	vec3 side = vec3(to.y, 0.0, -to.x);
	VERTEX = side * VERTEX.x + vec3(to.x, 0.0, to.y) * VERTEX.z + vec3(0.0, VERTEX.y * mix(0.45, 1.0, heat), 0.0);
}

void fragment() {
	float y = 1.0 - UV.y;
	float x = (UV.x - 0.5) * 2.0;
	float t = TIME * 0.9 + seed * 7.0;
	x += (vn(vec2(y * 2.2 - t * 1.1, seed * 5.0)) - 0.5) * 0.7 * y;
	float body = fbm(vec2(x * 2.1 + seed * 9.0, y * 1.9 - t * 1.5));
	float width = mix(0.82, 0.1, pow(y, 0.8));
	float d = 1.0 - abs(x) / max(width, 0.01);
	float a = smoothstep(0.0, 0.55, d + (body - 0.5) * 1.1) * smoothstep(1.0, 0.45, y + (body - 0.5) * 0.5);
	a *= smoothstep(0.0, 0.1, y);
	float core = smoothstep(0.35, 1.1, d + (body - 0.5) * 0.7) * (1.0 - y * 0.75);
	vec3 c = mix(vec3(1.0, 0.2, 0.03), vec3(1.0, 0.56, 0.12), core);
	c = mix(c, vec3(1.0, 0.86, 0.52), smoothstep(0.55, 1.0, core) * heat);
	ALBEDO = c * mix(1.2, 2.2, core);
	ALPHA = a * mix(0.45, 0.85, core) * smoothstep(0.02, 0.25, heat);
}
