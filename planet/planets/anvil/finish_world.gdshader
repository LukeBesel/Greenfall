shader_type spatial;
// [anvil-finish] One of the other four worlds in Anvil's first clear evening (finish_sky.gd): a
// picture of the game's own globe, added to the sky as light, so its night side is simply sky and
// it can stand there faint before dusk and bright after.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D globe : source_color, filter_linear, repeat_disable;
uniform float show = 0.0;

void fragment() {
	vec4 g = texture(globe, UV);
	float r = length(UV * 2.0 - 1.0);
	ALBEDO = g.rgb * show * (1.0 - smoothstep(0.92, 1.0, r));
}
