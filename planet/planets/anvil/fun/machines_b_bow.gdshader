shader_type spatial;
// The small rainbow in the Manifold Tree's mist. UV.x 0..1 round the arc, UV.y 0 (red, outside) .. 1.
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled;
uniform float strength = 0.0;

void fragment() {
	vec3 c = clamp(abs(fract(UV.y * 0.78 + vec3(0.0, 0.667, 0.333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
	float edge = smoothstep(0.0, 0.3, UV.y) * smoothstep(1.0, 0.7, UV.y) * smoothstep(0.0, 0.25, UV.x) * smoothstep(1.0, 0.75, UV.x);
	ALBEDO = c * edge * strength;
}
