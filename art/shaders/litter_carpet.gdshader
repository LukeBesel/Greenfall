shader_type spatial;
render_mode cull_disabled;
// [art3] The litter carpet (planet/sites/sphere_litter.gd): one quad-ish sheet per piece, its kind
// (paper, cardboard, film, leaves, grit ...) picked from a 4 x 4 painted atlas by the instance
// colour's alpha, its outline cut by the atlas alpha. Instance colour rgb is the piece's tint.
// Distance: pieces drop out one by one (each by its own number) while the ones that stay grow and
// lean to the carpet's mean colour, so the far carpet is a quiet drift and its range ends without
// a line or sparkle. A dropped piece collapses in the vertex stage (no pixels are spent on it).
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_atlas : hint_normal, filter_linear_mipmap;
uniform float fade_from = 24.0;
uniform float fade_to = 60.0;
uniform float thin = 0.72;  // share of the pieces gone at the far end
uniform float grow = 0.4;   // how much the rest grow there
uniform vec3 far_mean : source_color = vec3(0.19, 0.165, 0.14);
uniform float far_amt = 0.78;
uniform vec4 coat : source_color = vec4(1.0, 1.0, 1.0, 0.0);  // [planet-world] the planet's dust, frost, salt or rust; a = amount
uniform float normal_depth = 0.9;

varying vec3 v_tint;
varying flat float v_far;
varying flat vec2 v_tile;
varying flat float v_foil;
varying float v_foot;
varying flat float v_lie;   // 0 at your feet, 1 where a piece is just part of the dirty ground
varying flat float v_stock_dust;  // how much of the planet's dust this piece wears, 0 .. 1
varying flat vec3 v_stock;  // carton dye, crease and ink coverage (-1 outside cardboard)

void vertex() {
	float kind = min(15.0, floor(COLOR.a * 16.0));
	// Use the tint already packed with this scrap. The fold and dye stay
	// fixed when it moves towards the scoop or crosses a loading boundary.
	float batch = fract(dot(COLOR, vec4(9.73, 17.91, 6.79, 33.32)));
	float curl = fract(7.91 * batch + 3.47 * COLOR.b);
	bool card = kind >= 3.0 && kind <= 5.0;
	bool paper = kind <= 2.0 || kind == 14.0;
	v_stock = vec3(batch, curl, card ? smoothstep(0.29, 0.39, batch) : -1.0);
	vec2 edge = UV - 0.5;
	if (kind <= 7.0 || kind == 13.0 || kind == 14.0) {
		// Keep both low edges in their ground plane. Shift the raised
		// crease and pinch opposite corners within the existing four faces.
		VERTEX.x += edge.y * ((batch - 0.5) * 0.24 + edge.x * (curl - 0.5) * 0.56);
		float tip = 1.0 - step(0.3, max(abs(edge.x), abs(edge.y)));
		VERTEX.xz += (vec2(curl, batch) - 0.5) * tip * vec2(0.28, 0.24);
		// Broad damp film slumps under the bottles in the same drift.
		float loft = (kind == 6.0 || kind == 7.0) ? 0.66 : 1.0;
		VERTEX.y *= mix(0.53, 1.0, curl) * loft;
	}
	v_tile = (vec2(mod(kind, 4.0), floor(kind * 0.25)) + 0.5) * 0.25;
	UV = v_tile + (UV - 0.5) * 0.25;
	v_foil = ((kind >= 6.0 && kind <= 8.0) || kind == 11.0) ? 1.0 : 0.0;
	vec3 origin = MODEL_MATRIX[3].xyz;
	float d = distance(origin, CAMERA_POSITION_WORLD);
	float f = smoothstep(fade_from, fade_to, d);
	// The packed tint is constant while the scoop moves a piece. Ease each
	// scrap out over a few metres before the entire cell is culled.
	float h = batch * 0.92;
	// From above a drift is hundreds of sheets. Past the ground at your feet they sink into the
	// dirt's own tone and a third are gone, so the earth shows between them (all in one pale dust,
	// they ran together into flat bright blotches).
	v_lie = smoothstep(7.0, 26.0, d);
	v_stock_dust = fract(batch * 13.7 + curl * 5.3);
	float drop = max(max(f * thin, 0.34 * v_lie), smoothstep(fade_to * 0.76, fade_to - 3.0, d));
	float keep = 1.0 - smoothstep(h, h + 0.08, drop);
	float fold = clamp(VERTEX.y * 20.0, 0.0, 1.0);
	v_tint = COLOR.rgb * (0.90 + 0.18 * fold);
	if (paper || card || kind == 6.0) {
		float wet = clamp(0.45 + edge.y * 1.2 + (batch - 0.5) * edge.x - fold * 0.43, 0.0, 1.0);
		vec3 stain = vec3(0.67, 0.59, 0.51);
		v_tint *= mix(vec3(1.0), OUTPUT_IS_SRGB ? stain : stain * stain, wet);
	}
	// The raised crease stays dry while the skirt darkens against wet dirt.
	v_foot = (1.0 - fold) * (1.0 - smoothstep(5.0, 16.0, d));
	VERTEX.xz *= 1.0 + f * grow;
	VERTEX *= keep;
	v_far = f;
}

void fragment() {
	// At a grazing angle one pixel can cover several atlas tiles. Limit
	// the footprint to one quarter tile and keep its taps inside the tile.
	vec2 dx = dFdx(UV);
	vec2 dy = dFdy(UV);
	float span = max(length(dx), length(dy));
	float limit = min(1.0, 0.0625 / max(span, 0.0001));
	float guard = clamp(span * 0.62, 0.001, 0.039);
	vec2 r = UV - v_tile;
	vec2 uv = v_tile + clamp(r, vec2(guard - 0.125), vec2(0.125 - guard));
	vec4 a = textureGrad(atlas, uv, dx * limit, dy * limit);
	a.a *= smoothstep(0.0, guard, 0.125 - max(abs(r.x), abs(r.y)));
	if (a.a < mix(0.5, 0.32, v_far)) {
		discard;
	}
	vec3 c = a.rgb;
	float quiet = max(v_far, smoothstep(0.004, 0.033, span));
	if (v_stock.z >= 0.0) {
		// Rain-softened corrugation, faded shipping bands and labels.
		// Keep the large tape on the atlas visible through the old ink.
		vec3 pulp = mix(vec3(0.355, 0.276, 0.205), vec3(0.62, 0.495, 0.345), v_stock.y);
		c = mix(c, OUTPUT_IS_SRGB ? pulp : pulp * pulp, 0.52);
		if (quiet < 1.0 && (v_stock.z > 0.0 || v_stock.y > 0.46)) {
			vec2 p = r * 4.0;
			float aa = 0.003 + span * 2.0;
			vec3 dye = v_stock.y > 0.5 ? vec3(0.19, 0.32, 0.30) : vec3(0.42, 0.19, 0.13);
			float band = abs(p.y + 0.24 - 0.12 * v_stock.x);
			float wash = 1.0 - smoothstep(0.033 - aa, 0.033 + aa, band);
			float ink = wash * v_stock.z * (1.0 - quiet);
			c = mix(c, OUTPUT_IS_SRGB ? dye : dye * dye, 0.84 * ink);
			vec2 p0 = p - vec2(0.18, 0.065 + 0.19 * v_stock.y);
			vec2 box = abs(p0) - vec2(0.11, 0.074);
			float ticket = 1.0 - smoothstep(-aa, aa, max(box.x, box.y));
			ticket *= smoothstep(0.46, 0.71, v_stock.y) * (1.0 - quiet);
			float rule = 1.0 - smoothstep(0.003, 0.014 + aa, abs(p0.y - 0.018));
			c = mix(c, vec3(OUTPUT_IS_SRGB ? 0.68 : 0.43) * (1.0 - 0.52 * rule), 0.84 * ticket);
		}
	}
	c *= v_tint;
	// [a2] soiled toward its torn edge (the atlas alpha falls off there): the piece sits in the dirt
	c *= mix(0.55, 1.0, smoothstep(0.5, 0.95, a.a));
	c *= 1.0 - (0.16 + 0.27 * quiet) * smoothstep(OUTPUT_IS_SRGB ? 0.36 : 0.14, 0.76, max(c.r, max(c.g, c.b)));
	float foot = v_foot * v_foot;
	// Dust lies unevenly: some sheets are fresh, some nearly buried, and it fills the creases first.
	float bury = clamp(0.35 + 0.75 * v_stock_dust + 0.5 * (0.5 - a.g), 0.0, 1.0);
	c = mix(c, coat.rgb * (0.3 + 0.6 * smoothstep(0.0, 0.6, dot(c, vec3(0.333)))), coat.a * bury);
	vec3 dirt = far_mean * mix(0.3, 0.72, v_stock_dust);
	c = mix(c, dirt, 0.68 * v_lie);
	ALBEDO = mix(c, dirt, max(v_far, 0.58 * quiet) * far_amt) * (1.0 - 0.34 * foot);
	AO = 1.0 - 0.56 * foot;
	ROUGHNESS = mix(0.92, 0.65, v_foil * (1.0 - quiet));
	SPECULAR = mix(0.16 + 0.13 * v_foil, 0.05, quiet) * (1.0 - 0.74 * foot);
	NORMAL_MAP = quiet < 1.0 ? textureGrad(normal_atlas, uv, dx * limit, dy * limit).rgb : vec3(0.5, 0.5, 1.0);
	NORMAL_MAP_DEPTH = normal_depth * (1.0 - quiet) * 0.49;
}
