shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// [planet-rime] Soft light lying on the ice, or the bloom round a flame (faces the eye). night_props.gd

uniform vec3 tint : source_color = vec3(1.0, 0.7, 0.4);
uniform float power = 0.4;
uniform float hole = 0.0;        // 0 = brightest in the middle; else where the brightest ring lies (0..1)
uniform bool face_eye = false;
uniform float breathe = 0.0;
instance uniform float fade = 1.0;

void vertex() {
	if (face_eye) {
		mat4 v = VIEW_MATRIX * MODEL_MATRIX;
		v[0].xyz = vec3(length(MODEL_MATRIX[0].xyz), 0.0, 0.0);
		v[1].xyz = vec3(0.0, length(MODEL_MATRIX[1].xyz), 0.0);
		v[2].xyz = vec3(0.0, 0.0, 1.0);
		MODELVIEW_MATRIX = v;
	}
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float g = hole > 0.0 ? exp(-pow((r - hole) / 0.17, 2.0)) : exp(-r * r * 4.5);
	g *= 1.0 - smoothstep(0.8, 1.0, r);
	ALBEDO = tint * g * power * fade * (1.0 - breathe * (0.5 + 0.5 * sin(TIME * 1.7)));
}
