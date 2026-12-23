shader_type spatial;
// White water: along the back where the whale lies in the sea (mode 0), or a ring that spreads
// where it sings or dives (mode 1). Laid flat on the sea by whale.gd and song_props.gd.
render_mode unshaded, shadows_disabled, depth_draw_never, blend_mix, cull_disabled;

uniform int mode = 0;
uniform float show = 1.0;
uniform float grown = 0.5;  // mode 1: 0 to 1
uniform vec3 color : source_color = vec3(0.86, 0.95, 0.97);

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
	vec2 p = (UV - 0.5) * 2.0;
	float d = length(p);
	float a;
	if (mode == 0) {
		float n = vnoise(p * vec2(5.0, 11.0) + vec2(TIME * 0.3, TIME * 0.7)) * 0.6 + vnoise(p * vec2(13.0, 27.0) - TIME * 0.5) * 0.4;
		a = smoothstep(1.0, 0.62, d) * smoothstep(0.42, 0.7, n + 0.25 * smoothstep(0.9, 0.5, d)) * 0.75;
	} else {
		float n = vnoise(p * 9.0 + 3.0);
		float ring = smoothstep(0.075, 0.0, abs(d - grown * 0.92));
		float inner = smoothstep(0.05, 0.0, abs(d - grown * 0.66)) * 0.5;
		a = (ring + inner) * (0.45 + 0.55 * n) * (1.0 - grown);
	}
	ALBEDO = color;
	ALPHA = clamp(a * show, 0.0, 1.0);
}
