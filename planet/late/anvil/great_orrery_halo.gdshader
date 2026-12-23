shader_type spatial;
// [late] The soft light in the dusty air round the orrery's sun: one card that faces the camera.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float night = 0.0;
uniform vec3 warm : source_color = vec3(1.0, 0.5, 0.2);
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	float k = max(0.0, 1.0 - length(UV - 0.5) * 2.0);
	ALBEDO = warm;
	ALPHA = (k * k * k * 0.3 + pow(k, 7.0) * 0.4) * mix(0.3, 1.0, night);
}
