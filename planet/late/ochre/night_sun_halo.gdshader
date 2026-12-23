shader_type spatial;
// [late] The soft light in the air round the lens: one card that faces the camera, no hard edge.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float night = 0.0;
uniform vec3 warm : source_color = vec3(1.0, 0.58, 0.24);
void vertex() {
	float far_m = distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD);
	VERTEX.xy *= 1.0 + min(far_m / 500.0, 3.0);  // from across the plain it still reads as a light
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float k = max(0.0, 1.0 - r);
	ALBEDO = warm;
	ALPHA = (k * k * k * 0.3 + pow(k, 7.0) * 0.6) * night;
}
