shader_type spatial;
// [late] The light in the air round the lens: one card that faces the camera, no hard edge. It stands a little before
// the lens, so that the arms and petals drown in the light as they would before a low sun; close by it thins out.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float night = 0.0;
uniform float reach = 75.0;     // half the card, metres
uniform vec3 warm : source_color = vec3(1.0, 0.56, 0.2);
uniform vec3 hot : source_color = vec3(1.0, 0.84, 0.54);
varying float far_m;
void vertex() {
	vec3 to = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz;
	far_m = length(to);
	float fwd = min(9.0, far_m * 0.35);
	float grow = 1.0 + min(far_m / 500.0, 3.0);  // from across the plain it still reads as a light
	VERTEX.xy *= grow * (far_m - fwd) / max(far_m, 1.0);
	mat4 at = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	at[3].xyz += to / max(far_m, 1.0) * fwd;
	MODELVIEW_MATRIX = VIEW_MATRIX * at;
}
void fragment() {
	float m = length(UV - 0.5) * 2.0 * reach;
	float open = smoothstep(15.0, 110.0, far_m);
	float glare = exp(-m * m / 46.0) * mix(0.12, 0.85, open);
	float near = exp(-m / 8.5) * mix(0.3, 0.8, open);
	float wide = exp(-m / 24.0) * mix(0.16, 0.34, open);
	float edge = 1.0 - smoothstep(reach * 0.45, reach, m);
	float k = edge * night;
	ALBEDO = (hot * glare + mix(warm, hot, 0.35) * near + warm * wide) * k;
	// It also covers a little of what is behind: gold laid on a violet sky would only turn it pink.
	ALPHA = clamp(glare * 0.5 + near * 0.55 + wide * 0.8, 0.0, 0.8) * k;
}
