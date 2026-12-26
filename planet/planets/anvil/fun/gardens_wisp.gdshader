shader_type spatial;
// The small green light that hangs over a late garden by night (gardens.gd) until someone has come.
// It breathes once in nine seconds and never flashes; far off it keeps a size that can be seen.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float amount = 1.0;

void vertex() {
	vec3 centre = (MODEL_MATRIX * vec4(0.25 * sin(TIME * 0.31), 2.1 + 0.3 * sin(TIME * 0.42), 0.25 * cos(TIME * 0.27), 1.0)).xyz;
	float far = max(1.0, distance(centre, CAMERA_POSITION_WORLD) / 22.0);
	vec3 wp = centre + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * far;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
}

void fragment() {
	float d = clamp(1.0 - length(UV - 0.5) * 2.0, 0.0, 1.0);
	float glow = d * d * 0.35 + pow(d, 6.0) * 0.9;
	ALBEDO = vec3(0.45, 1.0, 0.42) * glow * amount * (0.85 + 0.15 * sin(TIME * 0.7));
}
