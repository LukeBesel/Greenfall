shader_type spatial;
// The coloured patch of light a glass bell leaves on the ground, in place of a black shadow.
render_mode blend_mix, depth_draw_never, shadows_disabled, specular_disabled;

uniform vec3 tint : source_color = vec3(0.4, 0.8, 0.6);

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	ALBEDO = tint * 0.75;
	NORMAL = normalize((VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * vec3(0.0, 1.0, 0.0), 0.0)).xyz);
	ALPHA = (1.0 - smoothstep(0.5, 1.0, d)) * mix(0.42, 0.62, smoothstep(0.3, 0.75, d));
}
