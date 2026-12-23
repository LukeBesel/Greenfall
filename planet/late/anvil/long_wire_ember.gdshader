shader_type spatial;
// [late] Embers over the slag channel of The Long Wire: small warm lights that rise slowly, drift and go out.
// INSTANCE_CUSTOM: x where in its rise it starts, y how fast, z how it drifts.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform float night = 0.0;
varying float life;

void vertex() {
	float t = fract(INSTANCE_CUSTOM.x + TIME * mix(0.035, 0.075, INSTANCE_CUSTOM.y));
	life = t;
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 up = normalize(MODEL_MATRIX[1].xyz);
	vec3 side = normalize(MODEL_MATRIX[0].xyz);
	vec3 at = o + up * (t * mix(2.2, 5.0, INSTANCE_CUSTOM.z)) + side * sin(t * 5.0 + INSTANCE_CUSTOM.z * 20.0) * 0.45;
	vec3 r = INV_VIEW_MATRIX[0].xyz;
	vec3 u = INV_VIEW_MATRIX[1].xyz;
	VERTEX = at + (r * VERTEX.x + u * VERTEX.y) * mix(1.0, 0.45, t);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float a = pow(clamp(1.0 - d, 0.0, 1.0), 2.0) * smoothstep(0.0, 0.12, life) * (1.0 - smoothstep(0.45, 1.0, life));
	ALBEDO = mix(vec3(1.0, 0.5, 0.14), vec3(0.9, 0.16, 0.03), life) * a * mix(0.9, 2.2, night);
}
