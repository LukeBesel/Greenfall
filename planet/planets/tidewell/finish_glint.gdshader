shader_type spatial;
// [tw-finish] A far light seen over water at dusk (finish_film.gd): a lighthouse lantern or the
// lamps of another base, low on the horizon. A small hot core, a soft halo, no rays. One
// MultiMesh; each light's colour and how far it is on (alpha) come from its instance colour, its
// own slow shimmer from INSTANCE_CUSTOM.r. Always faces the camera.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

varying vec4 tint;
varying float phase;

void vertex() {
	tint = COLOR;
	phase = INSTANCE_CUSTOM.r * 6.283;
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 c = (UV - 0.5) * 2.0;
	float r2 = dot(c, c);
	float core = exp(-r2 * 70.0);
	float halo = exp(-r2 * 6.0) * 0.16 * (1.0 - smoothstep(0.6, 1.0, r2));
	float air = 0.94 + 0.06 * sin(TIME * 2.3 + phase);  // the air between: a slow shimmer, not a blink
	ALBEDO = tint.rgb * (core * 2.4 + halo) * tint.a * air;
}
