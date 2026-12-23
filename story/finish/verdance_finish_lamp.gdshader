shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
// [verdance-finish] The panes of the riverside lamps: each comes on as `front` (metres from Lumi) passes it.

uniform float front = 0.0;
uniform vec2 lumi = vec2(-20.0, 0.0);
uniform mat4 to_site = mat4(1.0);
uniform vec3 lamp : source_color = vec3(1.0, 0.72, 0.38);
varying float on;

void vertex() {
	vec2 at = (to_site * vec4(MODEL_MATRIX[3].xyz, 1.0)).xz;
	on = smoothstep(0.0, 5.0, front - distance(at, lumi));
}

void fragment() {
	ALBEDO = mix(vec3(0.02, 0.022, 0.025), lamp * 1.9, on);
}
