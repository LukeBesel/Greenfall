shader_type spatial;
// [late works] Paper windows: ivory by day with a little warmth behind them, lamps behind them by night.
// UV in metres from the pane's lower corner, UV2 its size, COLOR.b its own number.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float night = 0.0;
uniform vec3 lamp : source_color = vec3(1.0, 0.6, 0.27);

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }

void fragment() {
	vec2 u = UV / max(UV2, vec2(0.01));
	float fibre = vn(UV * vec2(9.0, 34.0) + COLOR.b * 20.0) * 0.5 + vn(UV * vec2(40.0, 13.0)) * 0.5;
	fibre = mix(fibre, 0.5, smoothstep(0.01, 0.06, fwidth(UV.x)));
	vec2 o = (u - vec2(0.5 + (COLOR.b - 0.5) * 0.35, 0.42)) * vec2(1.25, 1.05);
	float pool = exp(-dot(o, o) * 2.4);
	float edge = smoothstep(0.0, 0.1, min(min(u.x, 1.0 - u.x) * UV2.x, min(u.y, 1.0 - u.y) * UV2.y));
	vec3 c = vec3(0.8, 0.68, 0.5) * (0.86 + 0.2 * fibre) * mix(0.75, 1.0, edge);
	ALBEDO = c * mix(1.0, 0.5, night);
	ROUGHNESS = 0.85;
	SPECULAR = 0.15;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	float own = 0.8 + 0.4 * fract(COLOR.b * 7.3);
	vec3 glow = mix(lamp, vec3(1.0, 0.8, 0.5), pool * 0.6);
	EMISSION = glow * (0.86 + 0.24 * fibre) * mix(0.6, 1.0, edge) * own * mix(0.22 * (0.4 + pool), 0.62 + 1.0 * pool, night);
}
