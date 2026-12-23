shader_type spatial;
// [late] The petals' mirrors: silvered glass. At night they show the lens they lean over.
uniform float night = 0.0;
void fragment() {
	ALBEDO = vec3(0.84, 0.89, 0.93);
	METALLIC = 1.0;
	ROUGHNESS = 0.07;
	EMISSION = mix(vec3(0.03, 0.035, 0.04), vec3(1.0, 0.56, 0.22) * mix(0.62, 0.16, clamp(UV.y / 6.0, 0.0, 1.0)), night);
}
