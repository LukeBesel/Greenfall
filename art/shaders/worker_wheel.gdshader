shader_type spatial;
// [a1] A worker's wheel in one draw (robots/robot_visual.gd): rubber tyre and painted hub on one
// surface. Vertex colour R = baked occlusion, G = 1 on the hub's faces (art/models/robots/
// build_workers.py). The hub takes the robot's panel colour, dulled and dirtied like its paint.
render_mode diffuse_burley;

uniform vec4 rubber : source_color = vec4(0.06, 0.06, 0.065, 1.0);
uniform vec4 hub : source_color = vec4(0.86, 0.83, 0.74, 1.0);
uniform float grime : hint_range(0.0, 1.0) = 0.5;

void fragment() {
	float k = step(0.5, COLOR.g);
	float ao = mix(0.55, 1.0, COLOR.r);
	vec3 hub_c = mix(hub.rgb, hub.rgb * vec3(0.5, 0.42, 0.34), grime * (1.0 - COLOR.r) * 1.4);
	ALBEDO = mix(rubber.rgb, hub_c, k) * ao;
	ROUGHNESS = mix(0.88, 0.5, k);
	METALLIC = 0.0;
}
