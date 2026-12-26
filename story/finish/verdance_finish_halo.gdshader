shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, cull_disabled, depth_draw_never, fog_disabled;
// [verdance-finish] The air round a riverside lamp, for screens without glow. Faces the camera.

uniform float front = 0.0;
uniform vec2 lumi = vec2(-20.0, 0.0);
uniform mat4 to_site = mat4(1.0);
uniform vec3 lamp : source_color = vec3(1.0, 0.62, 0.28);
varying float on;

void vertex() {
	vec2 at = (to_site * vec4(MODEL_MATRIX[3].xyz, 1.0)).xz;
	on = smoothstep(0.0, 5.0, front - distance(at, lumi));
	vec4 c = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	c.xy += VERTEX.xy;
	POSITION = PROJECTION_MATRIX * c;
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float a = pow(max(1.0 - r, 0.0), 3.0);
	ALBEDO = lamp * a * 0.32 * on;
}
