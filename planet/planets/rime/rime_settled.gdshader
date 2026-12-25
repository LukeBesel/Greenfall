shader_type spatial;
// Settled snow and icicles of a Rime base (rime_settled.gd), one mesh a base.
//   COLOR.r  0 snow, 1 ice    COLOR.g  when it melts, 0 first .. 1 last    COLOR.a  its shade
//   CUSTOM0  from the point the piece shrinks to, to this corner
// Ice is thin and clear: a low sun behind an eave shines through it (BACKLIGHT).
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D snow_tex : source_color, hint_default_white, repeat_enable, filter_linear_mipmap;
uniform vec3 snow_tint : source_color = vec3(0.9, 0.95, 1.0);
uniform vec3 ice_thin : source_color = vec3(0.62, 0.78, 0.88);
uniform vec3 ice_edge : source_color = vec3(0.9, 0.95, 1.0);
uniform float melt = 0.0;

const float SPREAD = 0.3;  // rime_settled.gd SPREAD

varying float gone;

void vertex() {
	gone = clamp((melt * (1.0 + SPREAD) - COLOR.g) / SPREAD, 0.0, 1.0);
	vec3 foot = VERTEX - CUSTOM0.xyz;
	// Snow sinks and draws in from its rim; an icicle gets short first, then thin.
	float down = COLOR.r > 0.5 ? (1.0 - gone) * (1.0 - gone) : 1.0 - gone;
	float across = COLOR.r > 0.5 ? 1.0 - gone * gone : sqrt(1.0 - gone);
	VERTEX = foot + CUSTOM0.xyz * vec3(across, down, across);
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 snow = texture(snow_tex, UV * 0.7).rgb * snow_tint * mix(vec3(0.72, 0.8, 0.94), vec3(1.0), COLOR.a);
	vec3 ice = mix(ice_thin * 0.55, ice_edge, 0.12 + 0.6 * rim);
	bool is_ice = COLOR.r > 0.5;
	ALBEDO = is_ice ? ice : snow * (1.0 - 0.14 * gone);
	ROUGHNESS = is_ice ? 0.14 : mix(0.93, 0.55, gone);
	SPECULAR = is_ice ? 0.6 : 0.35;
	BACKLIGHT = is_ice ? ice_thin * 0.7 : vec3(0.06, 0.07, 0.09);
}
