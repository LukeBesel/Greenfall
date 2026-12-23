shader_type spatial;
// [late works] The lanterns' glass: frosted by day, a warm steady flame colour by night.
uniform float night = 0.0;
uniform vec3 lamp : source_color = vec3(1.0, 0.6, 0.26);
void fragment() {
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(vec3(0.85, 0.74, 0.55), vec3(1.0, 0.8, 0.5), night);
	ROUGHNESS = 0.35;
	EMISSION = lamp * mix(0.2, 2.3, night) * mix(0.55, 1.0, face);
}
