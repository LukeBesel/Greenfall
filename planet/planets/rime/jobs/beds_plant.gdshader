shader_type spatial;
// The keeper's seedlings and the grown beds (beds_plants.gd), all in one: the colour comes from the mesh
// (sRGB) and COLOR.a says how far a corner may bend (0: pots, poles). droop 0 stands up, 1 hangs its head.
render_mode cull_disabled;

instance uniform float droop = 0.0;
uniform float tall = 0.5;

void vertex() {
	float h = clamp(VERTEX.y / tall, 0.0, 1.4) * COLOR.a;
	vec3 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float t = TIME * 1.1 + dot(at, vec3(1.7)) + VERTEX.x * 2.0;
	VERTEX.x += sin(t) * 0.012 * h;
	VERTEX.z += droop * h * h * tall * 0.62 + cos(t * 0.8) * 0.008 * h;
	VERTEX.y *= 1.0 - droop * 0.32 * h;
}

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	float grey = dot(c, vec3(0.3, 0.6, 0.1));
	c = mix(c, vec3(grey) * vec3(1.15, 1.0, 0.6), droop * 0.45 * COLOR.a);
	ALBEDO = c;
	ROUGHNESS = 0.72;
	SPECULAR = 0.3;
	BACKLIGHT = c * 0.35 * COLOR.a;
}
