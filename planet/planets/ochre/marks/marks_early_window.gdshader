shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// Coloured glass in leads. COLOR: the pane, alpha 1 for a lead. UV y 0..1 from the foot. woken: how far up the
// dust is off. glow: the light behind it.

uniform float woken : hint_range(0.0, 1.0) = 1.0;
uniform float glow = 0.85;

void fragment() {
	float lead = step(0.95, COLOR.a);
	float on = smoothstep(UV.y - 0.06, UV.y + 0.06, woken * 1.15 - 0.06);
	float ripple = 0.92 + 0.08 * sin(UV.x * 61.0 + sin(UV.y * 47.0) * 2.0);
	vec3 glass = COLOR.rgb * ripple;
	ALBEDO = mix(mix(vec3(0.34, 0.26, 0.19), glass * 0.55, on), vec3(0.07, 0.065, 0.06), lead);
	EMISSION = glass * glow * on * (1.0 - lead);
	ROUGHNESS = mix(mix(0.9, 0.12, on), 0.6, lead);
	METALLIC = lead * 0.4;
	SPECULAR = 0.5;
}
