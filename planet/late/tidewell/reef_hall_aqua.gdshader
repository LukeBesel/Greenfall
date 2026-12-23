shader_type spatial;
// [late works] The tanks' water, seen on their panes. UV2.x: 0 a clear pane, 1 the surface from below or above,
// 2 the far side, where the water goes blue, 3 a round tank. COLOR.a how much water one looks through.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform float night = 0.0;
uniform vec3 deep : source_color = vec3(0.02, 0.2, 0.3);
uniform vec3 mid : source_color = vec3(0.06, 0.46, 0.52);
uniform vec3 high : source_color = vec3(0.45, 0.86, 0.82);
varying vec3 lp;
varying flat float made;
float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }
// Slow nets of light, as at the bottom of a pool.
float ripple(vec2 p, float t) {
	mat3 m = mat3(vec3(-2, -1, 2), vec3(3, -2, 1), vec3(1, 2, 2));
	vec3 a = m * vec3(p, t) * 0.5;
	vec3 b = m * a * 0.4;
	vec3 c = m * b * 0.3;
	float d = min(min(length(0.5 - fract(a)), length(0.5 - fract(b))), length(0.5 - fract(c)));
	return min(pow(d, 6.0) * 22.0, 1.6);
}

void vertex() { lp = VERTEX; made = UV2.x; }

void fragment() {
	float face = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float shine = pow(1.0 - face, 3.0);
	float up = smoothstep(0.8, made > 2.5 ? 16.0 : 5.8, lp.y);
	vec3 c = mix(mix(deep, mid, smoothstep(0.0, 0.5, up)), high, smoothstep(0.45, 1.0, up) * 0.75);
	// Shafts of light, slowly wandering.
	float along = lp.x + lp.z * 0.8 + lp.y * 0.35;
	float shaft = smoothstep(0.45, 0.95, vn(vec2(along * 0.9 + TIME * 0.05, TIME * 0.07))) * up;
	float day = 1.0 - night;
	float a = COLOR.a;
	vec3 e;
	if (made > 0.5 && made < 1.5) {
		float r = ripple(lp.xz * 0.5, TIME * 0.12);
		c = mix(mid, high, clamp(0.35 + r, 0.0, 1.0));
		e = c * mix(0.4, 0.62, night) * (0.5 + r);
		a = clamp(a * (0.5 + 0.5 * r), 0.0, 0.92);
	} else if (made > 1.5 && made < 2.5) {
		// From the hall the water ends in blue; from outside one still sees the reef through it.
		a = FRONT_FACING ? a * 0.55 : min(a * 1.2, 0.95);
		e = c * (mix(0.5, 0.6, night) + shaft * 0.4);
	} else if (made > 2.5) {
		float edge = pow(1.0 - face, 1.7);
		a = a * mix(0.3, 1.5, edge);
		e = c * (mix(0.22, 0.75, night) + shaft * 0.14 + edge * mix(0.2, 0.7, night));
	} else {
		a = a * 0.42 + shine * 0.3 + shaft * 0.07;
		e = c * (mix(0.3, 0.5, night) + shaft * 0.35);
	}
	ALBEDO = c * 0.35;
	ROUGHNESS = 0.05;
	METALLIC = 0.0;
	SPECULAR = 0.55;
	EMISSION = e;
	ALPHA = a;
}
