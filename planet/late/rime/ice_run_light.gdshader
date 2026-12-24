shader_type spatial;
// [late] Lamps, lit panes and light lines of The Ice Run. COLOR.rgb the light's colour, COLOR.a how much of it burns by
// day; UV.x = metres along the line for the light in the tunnel (it swells softly as the sled comes), else under 0.
render_mode diffuse_burley, specular_schlick_ggx, shadows_disabled;
uniform float night = 0.0;
uniform float rider = -100.0;
uniform float energy = 2.0;

void fragment() {
	float d = UV.x - rider;
	float ahead = rider < 0.0 || UV.x < 0.0 ? 0.0 : smoothstep(-10.0, 0.0, d) * (1.0 - smoothstep(10.0, 40.0, d));
	float on = mix(COLOR.a, 1.0, night) * (1.0 + 0.35 * ahead);
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(vec3(0.5, 0.52, 0.55), COLOR.rgb, 0.55) * 0.6;
	ROUGHNESS = 0.3;
	EMISSION = COLOR.rgb * energy * on * mix(0.5, 1.0, face * face);
}
