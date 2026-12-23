shader_type spatial;
// Thick coloured glass, first pass: its far wall, seen through the near one. Lit like any other thing
// and laid over what is behind it, denser where the view runs along the wall. (Multiplying it into the
// picture would be truer, but the Compatibility renderer tone-maps the factor and turns it grey.)
render_mode blend_mix, cull_front, depth_draw_never, shadows_disabled, specular_schlick_ggx;

uniform vec3 tint : source_color = vec3(0.4, 0.8, 0.6);
uniform float heat : hint_range(0.0, 1.0) = 0.0;
uniform float glow = 0.0;

void fragment() {
	vec3 n = normalize(NORMAL);
	float nv = abs(dot(n, normalize(VIEW)));
	float deep = 1.0 - min(tint.r, min(tint.g, tint.b));
	ALBEDO = tint * mix(0.42, 0.7, nv) * (1.0 - heat);
	BACKLIGHT = tint * 0.45 * (1.0 - heat);
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
	EMISSION = vec3(1.0, 0.3, 0.05) * heat * 0.8 + tint * glow * 0.4;
	ALPHA = clamp(mix(0.07, 0.24, deep) / max(nv, 0.2) + heat * 0.5, 0.0, 0.95);
}
