shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;
// A smoke ring (ochre_fun_machines.gd): thick where one looks along it, gone at its edges, slightly torn.

uniform vec3 smoke : source_color = vec3(0.6, 0.55, 0.5);
uniform float on = 1.0;

void vertex() {
	float a = UV.x * TAU;
	VERTEX *= 1.0 + 0.05 * sin(a * 3.0 + TIME * 1.1) + 0.03 * sin(a * 7.0 - TIME * 0.8);
}

void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float torn = 0.82 + 0.18 * sin(UV.x * TAU * 5.0 + sin(UV.y * TAU) * 1.5 + TIME * 0.6);
	ALBEDO = smoke;
	ALPHA = pow(facing, 1.7) * torn * on * 0.6;
}
