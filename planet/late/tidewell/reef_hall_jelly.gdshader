shader_type spatial;
// [late works] Jellyfish in the tall cylinder: they rise and sink very slowly, the bell opening and closing a little.
// INSTANCE_CUSTOM = where in its drift, distance from the middle, size, slowness. UV.x 0 the bell, to 1 the arms' tips.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform float night = 0.0;
varying float arm;
varying vec3 op;

void vertex() {
	float ph = INSTANCE_CUSTOM.x;
	float t = TIME * mix(0.05, 0.09, INSTANCE_CUSTOM.w);
	arm = UV.x;
	op = VERTEX;
	vec3 v = VERTEX;
	float beat = sin(TIME * 0.9 + ph * 3.0 - arm * 3.5);
	float rim = clamp(1.0 - v.y / 0.42, 0.0, 1.0);
	v.xz *= 1.0 + beat * 0.11 * rim * (1.0 - arm * 0.5);
	v.y += beat * 0.03 * (1.0 - rim);
	v.x += sin(TIME * 0.5 + ph * 2.0 + v.y * 2.4) * 0.13 * arm;
	v.z += cos(TIME * 0.43 + ph + v.y * 2.1) * 0.13 * arm;
	v *= INSTANCE_CUSTOM.z;
	float r = INSTANCE_CUSTOM.y;
	VERTEX = v + vec3(cos(ph + t) * r, sin(t * 1.7 + ph * 4.0) * 0.7, sin(ph + t) * r);
}

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(1.8));
	float face = clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - face, 1.6);
	float spoke = 0.5 + 0.5 * cos(atan(op.z, op.x) * 16.0);
	float bell = 1.0 - step(0.05, arm);
	float a = mix(0.62 * (1.0 - arm * 0.7), 0.4 + 0.5 * rim + 0.12 * spoke, bell);
	ALBEDO = c * 0.8;
	ROUGHNESS = 0.3;
	EMISSION = c * (mix(0.35, 0.8, night) * (0.5 + 0.7 * rim * bell + 0.25 * spoke * bell));
	ALPHA = clamp(a, 0.0, 0.95);
}
