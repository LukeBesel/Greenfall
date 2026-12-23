shader_type spatial;
// Lamplight without a light (lake_props.gd): a soft halo that faces the eye, or (flat_on_ice) the pool of
// light a lamp throws on the ice. Added to what is there.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

#include "res://planet/planets/rime/tales/lake_noise.gdshaderinc"

uniform vec3 tint : source_color = vec3(1.0, 0.62, 0.28);
uniform float power = 0.5;
uniform bool flat_on_ice = false;

varying vec2 at;

void vertex() {
	at = VERTEX.xz * 0.6 + MODEL_MATRIX[3].xz;
	vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (!flat_on_ice) {
		float s = length(MODEL_MATRIX[0].xyz);
		vec3 mid = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		mid += normalize(-mid) * 0.18;
		v = mid + vec3(VERTEX.xy * s, 0.0);
	}
	POSITION = lifted(PROJECTION_MATRIX, v);
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float edge = max(1.0 - r, 0.0);
	float a = flat_on_ice ? edge * edge * (0.75 + 0.25 * edge) : pow(edge, 3.2) + 0.5 * pow(edge, 9.0);
	if (flat_on_ice) {
		a *= 0.72 + 0.4 * vnoise(at * 5.0);
	}
	float calm = 0.95 + 0.05 * sin(TIME * 1.3 + at.x) * sin(TIME * 2.1 + at.y * 3.0);
	ALBEDO = tint * a * power * calm;
}
