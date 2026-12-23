shader_type spatial;
// [late] Everything of The Long Wire that burns behind glass or in a grate. CUSTOM0.rgb = its colour, a = how much of
// it is left by day. COLOR.r is left alone. Brighter in the middle (UV 0..1), so a fire mouth is not a flat card.
render_mode diffuse_burley, specular_schlick_ggx;
uniform float night = 0.0;
varying vec4 tint;

void vertex() {
	tint = CUSTOM0;
}

void fragment() {
	float k = mix(tint.a, 1.0, night);
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float low = 0.72 + 0.28 * sin(TIME * 0.7 + UV.x * 3.0 + UV.y * 2.0);
	ALBEDO = mix(vec3(0.16, 0.12, 0.1), tint.rgb * 0.5, k);
	ROUGHNESS = 0.35;
	EMISSION = tint.rgb * k * mix(0.6, 1.0, face) * mix(1.0, low, 0.16) * 1.25;
}
