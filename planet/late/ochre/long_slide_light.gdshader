shader_type spatial;
// [late] The light line inside the rims of The Long Slide. By day a frosted strip; at dusk it comes up from the
// deck to the gallery; while Lumi rides, a soft swell runs on ahead of him. UV.x = metres along the line.
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
uniform float night = 0.0;
uniform float rider = -100.0;
uniform float total = 257.0;
uniform vec3 warm : source_color = vec3(1.0, 0.6, 0.24);
uniform vec3 hot : source_color = vec3(1.0, 0.86, 0.6);

void fragment() {
	float up = smoothstep(0.0, 0.25, night * 1.25 - (1.0 - UV.x / total) * 0.25);
	float d = UV.x - rider;
	float ride = rider < 0.0 ? 0.0 : 1.0;
	float ahead = ride * smoothstep(-4.0, 3.0, d) * (1.0 - smoothstep(8.0, 34.0, d));
	float bead = 0.5 + 0.5 * sin(UV.x * 0.5 - TIME * 2.4);
	float calm = 0.82 + 0.18 * sin(UV.x * 0.09 - TIME * 0.5);
	float e = up * mix(calm, 0.55, ride) + ahead * (0.75 + 0.45 * bead) * mix(0.55, 1.0, night);
	ALBEDO = mix(vec3(0.86, 0.8, 0.7), hot, clamp(e, 0.0, 1.0)) * 0.8;
	ROUGHNESS = 0.4;
	EMISSION = mix(warm, hot, clamp(ahead, 0.0, 1.0) * 0.7) * e * 2.0;
}
