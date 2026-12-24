shader_type spatial;
// Warmth over the open shaft once the lamp stays down there: a soft column of light in the mist.
render_mode unshaded, fog_disabled, shadows_disabled, blend_add, depth_draw_never, cull_disabled;
uniform float warm = 0.0;

void fragment() {
	float soft = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float h = 1.0 - min(UV.y * 2.0, 1.0);
	float drift = 0.8 + 0.2 * sin(UV.x * 18.0 + TIME * 0.35) * sin(h * 7.0 - TIME * 0.5);
	ALBEDO = vec3(1.0, 0.50, 0.20) * warm * 0.26 * soft * soft * pow(1.0 - h, 1.8) * drift;
}
