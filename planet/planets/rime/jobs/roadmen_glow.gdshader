shader_type spatial;
// The soft light round a marker's lamp, turned to the eye. It keeps a little size far away, so the
// markers can be counted across the ice at night.
render_mode blend_add, depth_draw_never, unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 tint : source_color = vec3(1.0, 0.7, 0.36);
uniform float power = 1.1;

varying float near;

void vertex() {
	vec3 at = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float far = length(at);
	near = mix(0.35, 1.0, smoothstep(6.0, 40.0, far));  // the lamp itself is seen from close by
	at *= 1.0 - 0.5 / max(far, 1.0);
	float size = max(1.0, far * 0.026);
	POSITION = PROJECTION_MATRIX * vec4(at + vec3(VERTEX.xy * size, 0.0), 1.0);
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float soft = pow(max(1.0 - d, 0.0), 2.6);
	ALBEDO = tint * soft * power * near;
	ALPHA = soft;
}
