shader_type spatial;
// [anvil-finish] Embers drifting over the works before the last furnace goes out (finish_air.gd).
// Stateless like the smoke: a spark's place follows from the film's second. INSTANCE_CUSTOM:
// x = phase, y = life (s), z = size (m), w = seed.
// In play over The Pour it runs on the engine's own time instead (live = 1, anvil_heat.gd).
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float clock = 0.0;
uniform float amount = 1.0;
uniform vec3 wind = vec3(0.83, 0.0, 0.56);
uniform float live = 0.0;
uniform float lift = 11.0;   // m it rises in its life
uniform float blow = 13.0;   // m the wind takes it

varying float v_a;

void vertex() {
	float now = clock + TIME * live;
	float age = fract(now / INSTANCE_CUSTOM.y + INSTANCE_CUSTOM.x);
	float s = INSTANCE_CUSTOM.w * 40.0;
	vec3 at = vec3(0.0, lift * age, 0.0) + wind * blow * age;
	at += vec3(sin(age * 7.0 + s), sin(age * 5.0 + s * 1.7) * 0.5, cos(age * 6.0 + s * 2.3)) * (0.5 + 1.4 * age);
	mat3 ax = mat3(normalize(MODEL_MATRIX[0].xyz), normalize(MODEL_MATRIX[1].xyz), normalize(MODEL_MATRIX[2].xyz));
	vec4 view = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz + ax * at, 1.0);
	// Never less than about a pixel and a half, so far ones glimmer instead of breaking up.
	float r = max(INSTANCE_CUSTOM.z, length(view.xyz) * 0.0024);
	view.xy += VERTEX.xy * 2.0 * r;
	v_a = smoothstep(0.0, 0.12, age) * (1.0 - smoothstep(0.55, 1.0, age)) * amount * (0.75 + 0.25 * sin(s + now * 2.0)) * smoothstep(2.0, 5.0, length(view.xyz));
	POSITION = PROJECTION_MATRIX * view;
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float core = exp(-r * r * 9.0);
	ALBEDO = mix(vec3(1.0, 0.2, 0.03), vec3(1.0, 0.72, 0.3), core) * (core * 2.4 + 0.5 * exp(-r * r * 3.0) * (1.0 - smoothstep(0.7, 1.0, r))) * v_a;
}
