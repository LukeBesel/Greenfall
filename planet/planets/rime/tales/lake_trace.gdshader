shader_type spatial;
// The marks Lumi's blades leave (lake_props.gd trace(), set_trace()): two thin scratches with a little
// shaved ice beside them. UV = (metres along, metres across), COLOR.a = how fresh.
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx, shadows_disabled;

#include "res://planet/planets/rime/tales/lake_noise.gdshaderinc"

void vertex() {
	POSITION = lifted(PROJECTION_MATRIX, (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	float px = max(fwidth(UV.y), 0.002);
	float d = abs(abs(UV.y) - 0.13);
	float cut = (1.0 - smoothstep(0.007, 0.007 + px, d)) * min(1.0, 0.032 / px);
	float shaved = exp(-d / 0.022) * smoothstep(0.35, 0.8, vnoise(vec2(UV.x * 17.0, UV.y * 70.0)));
	float press = 0.6 + 0.4 * vnoise(vec2(UV.x * 1.6, sign(UV.y) * 3.0));
	ALBEDO = vec3(0.88, 0.95, 1.0);
	ROUGHNESS = 0.8;
	SPECULAR = 0.3;
	EMISSION = vec3(0.1, 0.16, 0.2) * cut * COLOR.a;
	ALPHA = clamp(cut * 0.85 + shaved * 0.45, 0.0, 1.0) * press * COLOR.a;
}
