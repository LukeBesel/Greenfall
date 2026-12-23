shader_type spatial;
// Water falling from a tap (baths.gd): streaks run down a thin cylinder, thicker as the tap opens.
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled, diffuse_lambert;

uniform vec4 tint : source_color = vec4(0.75, 0.9, 0.95, 0.75);

void fragment() {
	float streak = 0.5 + 0.5 * sin(UV.x * 44.0 + sin(UV.y * 5.0 - TIME * 9.0) * 1.6);
	float run = 0.5 + 0.5 * sin(UV.y * 17.0 - TIME * 15.0 + UV.x * 19.0);
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = tint.rgb * (0.75 + 0.3 * streak);
	ALPHA = tint.a * (0.5 + 0.3 * streak + 0.2 * run) * smoothstep(0.0, 0.5, face);
	ROUGHNESS = 0.2;
}
