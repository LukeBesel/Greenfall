shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The arrows on the ground that lead to a race's next gate (planet/races/race_guide.gd), one MultiMesh.
// UV.x: 1 the arrow, 0 its dark rim. INSTANCE_CUSTOM.x: how strong, .y: its metres along the course.

uniform vec3 tint : source_color = vec3(0.35, 1.0, 0.55);
uniform float flow = 1.0;     // 0 with reduced motion
uniform float strength = 1.0;

varying flat float show;
varying flat float lift;

void vertex() {
	show = INSTANCE_CUSTOM.x;
	lift = 0.5 + 0.5 * sin(INSTANCE_CUSTOM.y * 0.13 - TIME * 2.6 * flow);  // a slow brighter wave, the way to go
}

void fragment() {
	ALBEDO = mix(vec3(0.01, 0.07, 0.06), mix(tint, vec3(1.0), 0.05 + 0.3 * lift), UV.x);
	ALPHA = mix(0.55, 0.95, UV.x) * show * strength;
}
