shader_type spatial;
// [anvil-finish] The light the pour throws on the ground beside its channel (finish_scene.gd): a
// soft additive band along the channel (UV.x metres along, UV.y across), brightest at the melt and
// falling off to nothing at its edges. It follows the same `head` and `tail` as finish_pour, so
// the glow runs and goes out with the metal. Works on every quality (no screen glow needed).
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float head = 0.0;
uniform float tail = -30.0;
uniform float fade = 16.0;
uniform float amount = 0.5;
uniform float length_m = 60.0;
uniform vec3 hot_col = vec3(1.0, 0.36, 0.08);

void fragment() {
	float along = UV.x;
	float d = abs(UV.y - 0.5) * 2.0;
	float arrived = 1.0 - smoothstep(head - 3.5, head + 1.5, along);
	float kept = smoothstep(tail - fade, tail, along);
	float heat = arrived * kept * smoothstep(0.0, 3.0, along) * (1.0 - smoothstep(length_m - 7.0, length_m - 0.5, along));
	float fall = exp(-d * d * 5.5) * (1.0 - smoothstep(0.7, 1.0, d));
	ALBEDO = hot_col * fall * heat * amount;
}
