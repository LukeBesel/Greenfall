shader_type spatial;
// A small boat's wake: two arms of broken foam that open behind it, churned water between them and
// a rim of it round the hull. The sheet lies on the sea, the boat at uv (0.5, 0.2), its stern
// toward uv.y = 1.
render_mode unshaded, shadows_disabled, depth_draw_never, blend_mix, cull_disabled;

uniform float fast = 0.0;    // 0 to 1
uniform float bend = 0.0;    // the way it turned lately
uniform float run = 0.0;     // metres sailed: the foam stays where it was made
uniform float light = 1.0;
uniform vec2 size = vec2(8.0, 13.0);
uniform vec3 color : source_color = vec3(0.84, 0.93, 0.95);

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = (UV - vec2(0.5, 0.2)) * size;
	float behind = max(p.y - 0.4, 0.0);
	p.x -= bend * behind * behind * 0.05;
	float n = vnoise(vec2(p.x * 2.3, (p.y - run) * 1.7)) * 0.6 + vnoise(vec2(p.x * 6.1, (p.y - run) * 4.3)) * 0.4;
	float gone = 1.0 - smoothstep(1.5, size.y * 0.76, behind);
	float open = 0.7 + behind * 0.27;
	float wide = 0.16 + behind * 0.05;
	float arms = smoothstep(wide, 0.0, abs(abs(p.x) - open)) * step(0.01, behind) * gone;
	float churn = smoothstep(0.75, 0.1, abs(p.x)) * smoothstep(1.1, 1.9, p.y) * (1.0 - smoothstep(2.0, 6.5, behind)) * 0.75;
	float hull = length(p / vec2(1.05, 1.85));
	float lap = smoothstep(0.24, 0.0, abs(hull - 1.0)) * (0.3 + 0.55 * fast);
	float a = (arms * 0.95 + churn) * fast * smoothstep(0.3, 0.62, n) + lap * smoothstep(0.36, 0.66, n + 0.08 * sin(TIME * 1.3));
	ALBEDO = color * light;
	ALPHA = clamp(a * 1.25, 0.0, 0.9);
}
