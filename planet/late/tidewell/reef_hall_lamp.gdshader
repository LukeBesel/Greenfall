shader_type spatial;
// [late works] The Reef Hall's glass floats: green sea glass by day, a warm steady light by night.
uniform float night = 0.0;
uniform vec3 lamp : source_color = vec3(1.0, 0.66, 0.34);
void fragment() {
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(vec3(0.42, 0.72, 0.64), vec3(1.0, 0.86, 0.64), night);
	ROUGHNESS = 0.15;
	EMISSION = mix(vec3(0.3, 0.55, 0.45) * 0.15, lamp * 2.3, night) * mix(0.55, 1.0, face);
}
