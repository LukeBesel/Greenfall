shader_type spatial;
// [rime-fun] The low northern lights (lights.gd): wide sheets of light in slow folds, close to the
// horizon and once across the sky. Softer than the lights of Rime's great moment (rime_aurora.gdshader):
// no fine rays, no rose hem, nothing that swells. UV.x runs along the sheet, UV.y from the hem up;
// COLOR.r is the sheet's own phase, COLOR.g its share of violet, COLOR.b how bright it is.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform float strength = 0.0;
uniform float t_slow = 0.0;
uniform vec3 green : source_color = vec3(0.2, 0.86, 0.56);
uniform vec3 violet : source_color = vec3(0.47, 0.34, 0.9);

float h11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float n1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(h11(i), h11(i + 1.0), f);
}

void vertex() {
	float ph = COLOR.r * 20.0;
	float sway = sin(UV.x * 7.0 + t_slow * 0.16 + ph) + 0.45 * sin(UV.x * 17.0 - t_slow * 0.11 + ph * 2.0);
	VERTEX += NORMAL * sway * mix(14.0, 34.0, UV.y);
}

void fragment() {
	float x = UV.x;
	float y = UV.y;
	float ph = COLOR.r * 20.0;
	// Two broad folds drifting against each other; a little grain keeps the sheet from looking painted.
	float fold = n1(x * 9.0 - t_slow * 0.05 + ph) * 0.6 + n1(x * 21.0 + t_slow * 0.07 + ph * 3.0) * 0.4;
	float silk = 0.8 + 0.2 * n1(x * 90.0 + t_slow * 0.09 + ph * 5.0 + y * 1.5);
	float reach = mix(0.5, 1.0, n1(x * 6.0 + ph * 2.0 + t_slow * 0.03));
	float hem = smoothstep(0.0, 0.2, y + 0.05 * (fold - 0.5));
	float up = pow(clamp(1.0 - y / reach, 0.0, 1.0), 1.35);
	float ends = smoothstep(0.0, 0.2, x) * smoothstep(1.0, 0.8, x);
	float m = hem * up * ends * silk * mix(0.14, 1.0, smoothstep(0.12, 0.85, fold));
	vec3 col = mix(green, violet, clamp(smoothstep(0.1, 0.75, y / reach) * 0.85 + COLOR.g * n1(x * 4.0 + ph - t_slow * 0.02), 0.0, 1.0));
	ALBEDO = col * m * strength * COLOR.b;
}
