shader_type spatial;
// Steam, mist, soot, sparks and petals of the woken machines (machines_b_props.gd puffs()): a handful of
// quads that face the camera, one draw call, moved by one number (age, 0..1) and nothing per frame.
// INSTANCE_CUSTOM: x when this one starts (0..1), y which way it spreads (0..1 round), z its size.
render_mode skip_vertex_transform, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, diffuse_lambert_wrap, specular_disabled;
uniform float age = 0.0;
uniform float life = 0.5;     // the share of the show one of them lasts
uniform vec3 drift = vec3(0.0, 4.0, 0.0);
uniform float ease = 0.6;     // under 1: fast first, then hanging in the air
uniform float spread = 1.0;
uniform float sway = 0.0;
uniform float size_from = 0.4;
uniform float size_to = 2.0;
uniform vec3 tint : source_color = vec3(0.93, 0.92, 0.9);
uniform float strength = 0.4;
uniform float glow = 0.0;
uniform float petal = 0.0;    // 1: a small hard leaf that tumbles, not a soft puff
varying float fade;

void vertex() {
	float k = (age - INSTANCE_CUSTOM.x) / life;
	float on = step(0.0, k) * step(k, 1.0);
	k = clamp(k, 0.0, 1.0);
	float a = INSTANCE_CUSTOM.y * TAU;
	float far = pow(k, ease);
	vec3 at = drift * far + vec3(cos(a), 0.0, sin(a)) * spread * far;
	at += vec3(sin(k * 9.0 + a * 3.0), 0.0, cos(k * 7.0 + a * 5.0)) * sway * k;
	float size = mix(size_from, size_to, far) * INSTANCE_CUSTOM.z * on;
	float turn = a + k * (petal > 0.5 ? 14.0 : 0.8);
	vec2 q = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xy;
	q.x *= petal > 0.5 ? 0.35 + 0.65 * abs(sin(k * 11.0 + a)) : 1.0;
	VERTEX = (MODELVIEW_MATRIX * vec4(at, 1.0)).xyz + vec3(q * size, 0.0);
	NORMAL = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz + vec3(0.0, 0.0, 0.4));
	fade = smoothstep(0.0, 0.12, k) * (1.0 - smoothstep(petal > 0.5 ? 0.9 : 0.45, 1.0, k)) * on;
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float soft = petal > 0.5 ? step(length((UV - 0.5) * vec2(3.2, 2.0)), 1.0) : pow(clamp(1.0 - d, 0.0, 1.0), 1.4);
	ALBEDO = tint;
	EMISSION = tint * glow;
	ALPHA = soft * fade * strength;
}
