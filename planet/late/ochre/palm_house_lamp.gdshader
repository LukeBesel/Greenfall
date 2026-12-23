shader_type spatial;
// [late works] Lamp glass in the Palm House: frosted by day, a warm flame-coloured glow by night.
uniform float night = 0.0;
uniform vec3 lamp : source_color = vec3(1.0, 0.62, 0.28);
void fragment() {
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(vec3(0.93, 0.88, 0.76), vec3(1.0, 0.85, 0.6), night);
	ROUGHNESS = 0.3;
	EMISSION = lamp * (mix(0.12, 2.4, night) * mix(0.55, 1.0, face));
}
