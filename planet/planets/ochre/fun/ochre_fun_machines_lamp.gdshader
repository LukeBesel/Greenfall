shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// OH-7's headlamp as it warms up (ochre_fun_machines.gd): a soft glow that faces the camera.

uniform float on = 0.0;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], vec4(at, 1.0));
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float core = 1.0 - smoothstep(0.12, 0.34, r);
	float halo = pow(max(0.0, 1.0 - r), 2.4);
	ALBEDO = mix(vec3(1.0, 0.55, 0.2), vec3(1.0, 0.86, 0.6), core * on);
	ALPHA = (core * 0.9 + halo * 0.6) * on;
}
