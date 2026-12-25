shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// The window's colours on the ground: each corner of a pane follows the sun down to y = 0 of the window's frame.
// sun: the way to the sun in that frame.

uniform vec3 sun = vec3(0.0, 0.7, -0.7);
uniform float strength = 0.0;
varying float far;

void vertex() {
	vec3 s = normalize(sun);
	float t = VERTEX.y / max(s.y, 0.12);
	far = length(s.xz) * t;
	VERTEX = vec3(VERTEX.x - s.x * t, 0.05, VERTEX.z - s.z * t);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = strength * (1.0 - step(0.95, COLOR.a)) * (1.0 - smoothstep(4.0, 9.0, far) * 0.7);
}
