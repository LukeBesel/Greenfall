shader_type spatial;
// [late] The panes between the spokes of The Long Wire's great wheels: thick ember-coloured glass that lets the sky
// through by day and holds a furnace's light at night. UV.x = from the hub (0) to the rim (1), UV.y = across a pane.
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled, depth_draw_opaque;
uniform float night = 0.0;
varying float turn;

float h(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	turn = COLOR.b;
}

void fragment() {
	vec2 q = vec2(UV.x * 5.0, UV.y * 2.0);
	vec2 f = abs(fract(q) - 0.5);
	float lead = smoothstep(0.455, 0.475, max(f.x, f.y * (0.6 + 0.4)));
	float v = h(floor(q) + floor(turn * 40.0));
	vec3 glass = mix(vec3(0.7, 0.13, 0.025), vec3(1.0, 0.36, 0.06), v * 0.7 + UV.x * 0.3);
	ALBEDO = mix(glass * 0.4, vec3(0.03), lead);
	ROUGHNESS = mix(0.22, 0.6, lead);
	float deep = mix(1.0, 0.42, UV.x) * (0.75 + 0.35 * v);
	vec3 lit = mix(glass, mix(vec3(0.9, 0.24, 0.05), vec3(1.0, 0.52, 0.17), v), night);
	EMISSION = lit * (1.0 - lead) * mix(0.85, 0.62 * deep, night);
}
