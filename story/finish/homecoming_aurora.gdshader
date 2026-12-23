shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Rime's northern lights, for the way home (story/finish/homecoming_worlds.gd). UV.x runs round the pole,
// UV.y up the curtain. k 0..1: how much of it is there. still: no movement (reduced motion).
uniform float k = 0.0;
uniform float still = 0.0;
uniform float phase = 0.0;

float h1(float x) {
	return fract(sin(x * 127.1 + phase * 3.1) * 43758.55);
}

float n1(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(h1(i), h1(i + 1.0), f * f * (3.0 - 2.0 * f));
}

void fragment() {
	float t = TIME * (1.0 - still);
	float x = UV.x * 64.0;
	float rays = 0.45 + 0.55 * n1(x * 3.0 + t * 0.35) * n1(x * 9.0 - t * 0.5) * 2.0;
	float folds = smoothstep(0.25, 0.75, n1(x * 0.35 + t * 0.05 + phase * 7.0));
	float tall = mix(0.45, 1.0, n1(x * 1.3 - t * 0.12));
	float y = UV.y / tall;
	float body = smoothstep(0.0, 0.07, y) * exp(-y * 3.4) * (1.0 - smoothstep(0.8, 1.0, y));
	vec3 col = mix(vec3(0.16, 1.0, 0.5), vec3(0.1, 0.65, 0.85), smoothstep(0.1, 0.45, y));
	col = mix(col, vec3(0.5, 0.25, 0.9), smoothstep(0.4, 0.95, y));
	float there = smoothstep(0.0, 0.35, k * 1.35 - n1(x * 0.22 + 4.0) * 0.8);
	ALBEDO = col * body * rays * folds * there * k * 1.25;
}
