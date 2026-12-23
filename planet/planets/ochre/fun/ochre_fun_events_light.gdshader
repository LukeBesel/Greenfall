shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Sunlight thrown by a far mirror (ochre_fun_events_light.gd). part 0: the patch on the sand, eight
// facets that do not quite agree. part 1: the faint shaft it comes down.

uniform float on = 0.0;
uniform int part = 0;
uniform vec3 warm : source_color = vec3(1.0, 0.83, 0.52);

float pane(vec2 p, vec2 at, vec2 half_size) {
	vec2 q = abs(p - at) - half_size;
	return 1.0 - smoothstep(-0.05, 0.07, max(q.x, q.y));
}

void fragment() {
	ALBEDO = warm;
	if (part == 1) {
		float edge = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.6);
		ALPHA = on * edge * pow(1.0 - UV.y, 0.5) * smoothstep(1.0, 0.0, 1.0 - UV.y) * 0.1;
	} else {
		vec2 p = (UV - 0.5) * 2.6;
		float a = 0.0;
		for (int i = 0; i < 8; i++) {
			vec2 c = vec2(float(i % 4) - 1.5, float(i / 4) - 0.5);
			vec2 off = vec2(sin(float(i) * 2.4 + TIME * 0.7), cos(float(i) * 1.7 + TIME * 0.6)) * 0.03;
			a += pane(p, c * vec2(0.4, 0.62) + off, vec2(0.215, 0.32)) * (0.8 + 0.2 * sin(float(i) * 5.1));
		}
		float halo = pow(max(0.0, 1.0 - length(p) * 0.78), 2.0);
		ALPHA = on * (min(a, 1.35) * 0.5 + halo * 0.3);
	}
}
