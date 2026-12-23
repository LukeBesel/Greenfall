shader_type spatial;
// [anvil-finish] The black smoke of every stack in the film (finish_air.gd), one MultiMesh for all of
// them. A puff has no state: where it is, how big and how thin follow from the film's own second
// (`clock`), so any second can be drawn on its own (stills, a skip) and every run is the same.
// Instance origin = the stack's mouth. INSTANCE_CUSTOM: x = the puff's place in the row (0..1),
// y = the second its fire goes out, z = size, w = a seed. A puff that would have left the mouth
// after that second is never drawn: the plume lets go of the stack and drifts off.
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float clock = 0.0;
uniform float life = 15.0;
uniform float rise = 26.0;
uniform float drift = 62.0;
uniform vec3 wind = vec3(0.83, 0.0, 0.56);      // site axes
uniform vec3 lit_col = vec3(0.13, 0.095, 0.08);
uniform vec3 shade_col = vec3(0.018, 0.014, 0.014);
uniform vec3 ember_col = vec3(1.0, 0.24, 0.04);
uniform vec3 air_col = vec3(0.3, 0.15, 0.09);   // what far smoke sinks into
uniform float air_m = 900.0;
uniform vec3 sun_view = vec3(0.0, 1.0, 0.0);
uniform float amount = 1.0;

varying float v_a;
varying float v_age;
varying float v_seed;
varying float v_hot;
varying float v_far;

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	float turn = clock / life + INSTANCE_CUSTOM.x + 8.0;
	float age = fract(turn);
	float n = floor(turn);
	v_seed = INSTANCE_CUSTOM.w * 17.0 + n * 3.7;
	float left_at = clock - age * life;             // the second this puff left the mouth
	float on = step(left_at, INSTANCE_CUSTOM.y);
	float since = max(clock - INSTANCE_CUSTOM.y, 0.0);
	float size = INSTANCE_CUSTOM.z;
	vec2 j = vec2(h21(vec2(v_seed, 1.7)), h21(vec2(v_seed, 5.1))) - 0.5;
	vec3 at = vec3(0.0, rise * (1.0 - exp(-2.4 * age)) + 2.0 * age, 0.0) * mix(0.8, 1.15, j.x + 0.5);
	at += wind * drift * pow(age, 1.45);
	at += vec3(j.x, j.y * 0.7, -j.y) * 9.0 * age;
	at *= size;
	mat3 ax = mat3(normalize(MODEL_MATRIX[0].xyz), normalize(MODEL_MATRIX[1].xyz), normalize(MODEL_MATRIX[2].xyz));
	vec3 centre = MODEL_MATRIX[3].xyz + ax * at;
	float r = mix(1.7, 15.0, pow(age, 0.72)) * size * mix(0.8, 1.2, j.y + 0.5);
	float a = (j.x + j.y) * 6.0 + age * (j.x > 0.0 ? 1.1 : -1.1);
	vec2 q = VERTEX.xy * 2.0 * r;
	q = vec2(q.x * cos(a) - q.y * sin(a), q.x * sin(a) + q.y * cos(a));
	vec4 view = VIEW_MATRIX * vec4(centre, 1.0);
	v_far = 1.0 - exp(-length(view.xyz) / air_m);
	view.xy += q;
	// Thin at the mouth's first moment, thick, then spread out into the lid; what is left after the
	// fire is out clears sooner than it would have.
	v_a = on * smoothstep(0.0, 0.03, age) * (1.0 - smoothstep(0.55, 1.0, age)) * (1.0 - smoothstep(3.0, 10.0, since)) * amount;
	v_age = age;
	v_hot = exp(-age * 26.0) * on * (1.0 - smoothstep(-1.5, 0.0, clock - INSTANCE_CUSTOM.y));
	POSITION = PROJECTION_MATRIX * view;
	if (v_a < 0.004) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	}
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float n = vn(q * 1.6 + v_seed) * 0.55 + vn(q * 3.7 + v_seed * 1.7) * 0.3 + vn(q * 8.1 + v_seed * 2.3) * 0.15;
	float a = smoothstep(1.0, 0.25, r + (0.5 - n) * 0.85);
	vec3 nrm = normalize(vec3(q.x, -q.y, 0.75) + vec3(n - 0.5) * 1.1);
	float lit = clamp(dot(nrm, normalize(sun_view)) * 0.6 + 0.35 + (n - 0.5) * 0.7, 0.0, 1.0);
	vec3 c = mix(shade_col, lit_col, lit);
	c = mix(c, air_col, v_far);
	c += ember_col * v_hot * (0.35 + 0.65 * n) * 1.3;
	ALBEDO = c;
	ALPHA = clamp(a * v_a * mix(0.92, 0.5, v_age) * mix(1.0, 0.75, v_far), 0.0, 1.0);
}
