shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The light over a base once Ochre's lamp line is whole (ochre_lamp_switch.gd): a soft column,
// brightest at the foot, gone at the top, and thin at its edges. Faint by day.

uniform float on = 0.0;
uniform float dark = 0.0;
uniform vec3 warm : source_color = vec3(1.0, 0.66, 0.3);

void fragment() {
	float edge = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.2);
	float h = 1.0 - UV.y;  // 0 at the foot
	ALBEDO = warm;
	ALPHA = on * edge * pow(max(0.0, 1.0 - h * 1.02), 1.7) * mix(0.05, 0.34, dark);
}
