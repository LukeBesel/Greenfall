shader_type spatial;
// Second pass over ochre_moment_bells_glass: the near wall. Colour, the dark thick edge, the highlights
// of the suns, a long soft reflection of the sky, and the glow of glass that is still hot.
render_mode blend_mix, cull_back, depth_draw_never, shadows_disabled, specular_schlick_ggx;

uniform vec3 tint : source_color = vec3(0.4, 0.8, 0.6);
uniform float heat : hint_range(0.0, 1.0) = 0.0;
uniform float glow = 0.0;

void fragment() {
	vec3 n = normalize(NORMAL);
	float nv = clamp(dot(n, normalize(VIEW)), 0.0, 1.0);
	float edge = pow(1.0 - nv, 2.5);
	float deep = 1.0 - min(tint.r, min(tint.g, tint.b));
	float cool = 1.0 - heat;
	float sky = smoothstep(0.42, 0.5, -n.x) * (1.0 - smoothstep(0.6, 0.7, -n.x)) * (1.0 - smoothstep(0.35, 0.6, abs(n.y)));
	sky += 0.4 * smoothstep(0.66, 0.72, n.x) * (1.0 - smoothstep(0.76, 0.84, n.x)) * (1.0 - smoothstep(0.35, 0.6, abs(n.y)));
	ALBEDO = mix(tint * mix(0.56, 0.24, edge), vec3(0.95), sky * 0.6) * cool;
	BACKLIGHT = tint * 0.28 * cool;
	ROUGHNESS = 0.06;
	SPECULAR = 0.8;
	vec3 hot = mix(vec3(1.0, 0.24, 0.03), vec3(1.0, 0.58, 0.16), nv);
	EMISSION = hot * heat * 1.3 + tint * glow * (0.4 + 0.6 * edge);
	ALPHA = clamp(mix(mix(0.1, 0.46, deep) + edge * 0.5 + sky * 0.3, 0.95, heat), 0.0, 1.0);
}
