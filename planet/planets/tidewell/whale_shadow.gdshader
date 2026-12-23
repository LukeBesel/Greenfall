shader_type spatial;
// The whale under the water: its outline laid flat on the sea, dark and wavering (the sea itself is
// not see-through). whale.gd fades it in as the whale goes down.
render_mode unshaded, shadows_disabled, depth_draw_never, blend_mix, cull_back;

#include "whale_bend.gdshaderinc"

uniform vec3 deep : source_color = vec3(0.015, 0.06, 0.09);
uniform float show = 0.0;
uniform float lift_m = 0.12;

varying float tip;

void vertex() {
	vec3 n = NORMAL;
	float up = n.y;
	whale_bend(VERTEX, NORMAL, CUSTOM0);
	VERTEX.x += sin(TIME * 1.3 + VERTEX.z * 0.7) * 0.012 * size_m;
	VERTEX.z += sin(TIME * 1.1 + VERTEX.x * 0.9) * 0.008 * size_m;
	VERTEX.y = lift_m + up * 0.02;
	tip = CUSTOM0.x;
}

void fragment() {
	ALBEDO = deep;
	ALPHA = show * mix(1.0, 0.55, tip);
}
