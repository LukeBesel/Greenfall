shader_type spatial;
// [late works] The Palm House's panes: almost nothing face on, a slip of sky at a glancing angle, and the
// fine glazing bars drawn here so that they stay clean lines from 3 m and from 200 m.
//   UV.x   bars counted along the wall, UV.y metres up the pane; UV2 metres between bars, between laps
//   COLOR  rgb tint of the glass, a: how much of the tint
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform float night = 0.0;
uniform vec3 bar_colour : source_color = vec3(0.86, 0.85, 0.79);
uniform vec3 lamp : source_color = vec3(1.0, 0.6, 0.27);

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }

// How much of the pixel a line of half width `hw` covers, `d` metres from its middle, `px` metres a pixel.
float line(float d, float hw, float px) {
	float w = max(hw, px * 0.6);
	return (1.0 - smoothstep(w - px * 0.6, w + px * 0.6, d)) * hw / w;
}

void fragment() {
	vec2 g = vec2(UV.x, UV.y / UV2.y);
	vec2 px = fwidth(g) * UV2;
	vec2 d = abs(fract(g + 0.5) - 0.5) * UV2;
	float bar = max(line(d.x, 0.017, px.x), line(d.y, 0.009, px.y) * 0.75);
	vec2 pane = floor(g);
	float seed = h21(pane + 3.0);
	float far = smoothstep(0.1, 0.45, max(px.x, px.y));
	// No two panes hang quite alike, so each catches its own bit of sky.
	vec3 lean = (vec3(seed, fract(seed * 7.31), fract(seed * 19.7)) - 0.5) * 0.085 * (1.0 - far);
	vec3 nn = normalize(NORMAL + lean);
	float face = clamp(abs(dot(nn, VIEW)), 0.0, 1.0);
	float shine = pow(1.0 - face, 3.0);
	float out_side = FRONT_FACING ? 1.0 : 0.0;
	// Coloured panes here and there: Ochre's money is glass.
	float gem = step(0.945, fract(seed * 31.7)) * (1.0 - far * 0.6);
	vec3 gem_c = seed < 0.4 ? vec3(0.35, 0.8, 0.78) : (seed < 0.75 ? vec3(0.98, 0.7, 0.3) : vec3(0.9, 0.5, 0.42));
	float tint = max(COLOR.a * 0.5, gem * 0.42);
	vec3 glass_c = mix(vec3(0.8, 0.93, 0.92), gem > 0.5 ? gem_c : COLOR.rgb, clamp(tint * 2.0, 0.0, 1.0));
	float a = mix(0.05, 0.2, out_side) + shine * mix(0.3, 0.6, out_side) + tint * mix(0.35, 0.6, out_side);
	// Dust in the corners.
	float dust = smoothstep(0.1, 0.0, min(d.x, d.y)) * 0.1 * (1.0 - far);
	// A cool slip of sky in every pane: the house reads as glass from far off, also against the dust.
	vec3 back = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, nn), 0.0)).xyz;
	vec3 sky = mix(vec3(0.62, 0.74, 0.76), vec3(0.2, 0.46, 0.72), clamp(back.y * 1.2, 0.0, 1.0)) * (1.0 - night) * mix(0.08, 0.48, out_side);
	NORMAL = nn;
	ALBEDO = mix(glass_c * mix(0.95, 0.6, tint), bar_colour, bar);
	METALLIC = mix((1.0 - tint) * 0.8, 0.0, bar);
	ROUGHNESS = mix(0.06, 0.55, bar);
	SPECULAR = 0.5;
	// By night the lamplight hangs in the panes, seen from the sand outside.
	float hang = night * out_side * (0.42 + 0.1 * seed * (1.0 - far)) * mix(1.0, 0.7, shine) * mix(0.42, 1.0, smoothstep(9.0, 48.0, length(VERTEX)));
	EMISSION = mix(mix(lamp, glass_c, tint * 0.45) * hang * 3.0 + sky * glass_c, bar_colour * lamp * night * mix(0.3, 0.06, out_side), bar);
	ALPHA = clamp(mix(a + dust + hang * 0.8, 0.97, bar), 0.0, 1.0);
}
