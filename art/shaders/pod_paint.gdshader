shader_type spatial;
// [pod2] Escape pod paint: Seedglider pearl / tangerine satin clear-coat (same palette and finish
// as art/shaders/ship_paint.gdshader on wt/ship), plus re-entry heat: a titanium heat-tint gradient
// (straw -> bronze -> blue-violet) rising from the base in streaks, with soot right at the bottom.
// heat 0 = factory clean, 1 = just landed. Height comes from UV.y (the lathed shell's UV.y is its
// height in metres) unless height_override >= 0. Works in Forward+, Mobile and Compatibility.

uniform bool rescue_panels = false;
uniform vec4 paint_color : source_color = vec4(0.93, 0.93, 0.91, 1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.3;
uniform float clearcoat_amt : hint_range(0.0, 1.0) = 0.6;
uniform float heat : hint_range(0.0, 1.0) = 0.0;
uniform float heat_top = 1.5;
uniform float height_override = -1.0;
uniform float pearl : hint_range(0.0, 1.0) = 0.4;

float hash(float x) { return fract(sin(x * 127.1) * 43758.5453); }

float hull_grain(vec2 p) {
	vec2 k = floor(p);
	vec2 v = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	float n = k.x + 73.0 * k.y;
	return mix(mix(hash(n), hash(n + 1.0), v.x), mix(hash(n + 73.0), hash(n + 74.0), v.x), v.y);
}

void fragment() {
	float y = height_override >= 0.0 ? height_override : UV.y;
	float h = clamp(1.0 - y / heat_top, 0.0, 1.0);
	// Vertical streaks: hot air dragged up the hull during re-entry.
	// [v11film] Soft and wide: the hard narrow streaks read as smeared stripes on the capsule.
	float s = 0.8 + 0.2 * sin(UV.x * 9.0 + sin(UV.x * 4.0) * 1.5);
	s *= 0.92 + 0.08 * hash(floor(UV.x * 6.0));
	float hs = clamp(h * (0.72 + 0.4 * s), 0.0, 1.0);
	vec3 straw = vec3(0.86, 0.74, 0.5);
	vec3 bronze = vec3(0.6, 0.4, 0.26);
	vec3 violet = vec3(0.3, 0.27, 0.42);
	vec3 soot = vec3(0.09, 0.08, 0.075);
	vec3 tint = mix(straw, bronze, smoothstep(0.25, 0.55, hs));
	tint = mix(tint, violet, 0.5 * smoothstep(0.7, 0.92, hs));
	vec3 col = paint_color.rgb;
	if (rescue_panels) {
		// Six bevelled thermal plates per course wrap around the capsule.
		// Width comes from the pixel footprint so seams recede at distance.
		float row = floor((UV.y - 0.42) / 0.92);
		vec2 cell = abs(fract(vec2(UV.x * 6.0 / 4.6 + 0.25 + 0.5 * row, (UV.y - 0.42) / 0.92)) - 0.5);
		float edge = max(max(cell.x, cell.y), (cell.x + cell.y) * 0.61);
		float aa = max(fwidth(edge), 0.003);
		if (row > 0.5) { col = vec3(0.84, 0.85, 0.83); }
		col *= 1.0 - 0.38 * smoothstep(0.43 - aa, 0.43 + aa, edge);
		col = mix(col, vec3(0.045, 0.052, 0.06), smoothstep(0.468 - aa, 0.468 + aa, edge));
	}
	// A faint pearlescent shift with the view angle.
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	col = mix(col, col * vec3(0.96, 0.99, 1.05), pearl * fres);
	col = mix(col, tint * mix(vec3(1.0), paint_color.rgb, 0.25), heat * 0.8 * smoothstep(0.22, 0.8, hs));
	col = mix(col, soot, heat * smoothstep(0.86, 1.0, hs));
	// Wider abrasion trails on the lower hull, broken by the flow of
	// re-entry. Fine chips fade with pixel size to avoid a crawling edge.
	float clean = 1.0 - heat;
	float trails = hull_grain(UV * vec2(16.0, 2.9));
	float patina = hull_grain(UV * 6.0);
	float band = heat * (1.0 - smoothstep(0.18, 1.84, y + 0.46 * trails - 0.3 * patina));
	float close = 1.0 - smoothstep(0.008, 0.045, length(fwidth(UV)));
	float flake = smoothstep(0.77, 0.98, hull_grain(UV * vec2(44.0, 29.0))) * close;
	col *= mix(vec3(0.82,0.86,0.89), vec3(1.0), clean);
	col *= 1.0 - band * (0.16 + 0.24 * trails) - heat * (0.07 * patina + flake * 0.26);
	ALBEDO = col;
	float burnt = heat * hs;
	ROUGHNESS = clamp(roughness + burnt * 0.35 + band * 0.16, 0.0, 1.0);
	METALLIC = 0.05 + burnt * 0.35;
	CLEARCOAT = clearcoat_amt * (1.0 - burnt);
	CLEARCOAT_ROUGHNESS = 0.18 + burnt * 0.4 + 0.08 * heat;
	RIM = 0.15;
	RIM_TINT = 0.4;
}
