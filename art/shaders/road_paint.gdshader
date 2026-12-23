shader_type spatial;
render_mode cull_disabled;

// StreetFurniture batches all markings. Vertex alpha is the original paint
// still visible, including gaps where the stripe has worn away completely.
uniform sampler2D life_tex : filter_nearest;
uniform float life_on = 0.0;
uniform vec3 pigment : source_color = vec3(0.86, 0.85, 0.80);
varying float v_repair;

void vertex() {
	v_repair = 0.0;
	if (life_on > 0.5) {
		vec2 site = UV * 2.0;
		vec2 block = floor(site / 36.0 + 0.5);
		vec2 texel = (block + 8.5) / 16.0;
		v_repair = textureLod(life_tex, texel, 0.0).a;
		// The middle lane straddles two blocks. Match the asphalt's blend
		// across its central third even on the narrow yellow dashes.
		vec2 d = site - 36.0 * block;
		vec2 side = abs(d.x) > abs(d.y) ? vec2(sign(d.x), 0.0) : vec2(0.0, sign(d.y));
		float mix_width = 4.7 / 3.0;
		float edge = 18.0 - max(abs(d.x), abs(d.y));
		if (edge < mix_width) {
			float other = textureLod(life_tex, texel + side / 16.0, 0.0).a;
			v_repair = mix(v_repair, other, 0.5 * (1.0 - edge / mix_width));
		}
	}
}

float paint_hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

// Soft patches anchored to the road, shared by adjacent pieces of a dash.
float paint_wear(vec2 site) {
	vec2 p = site * 6.0;
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(paint_hash(i), paint_hash(i + vec2(1.0, 0.0)), f.x),
			mix(paint_hash(i + vec2(0.0, 1.0)), paint_hash(i + vec2(1.0)), f.x), f.y);
}

void fragment() {
	vec2 site = UV * 2.0;
	vec2 footprint = fwidth(site);
	float close = 1.0 - smoothstep(0.035, 0.12, max(footprint.x, footprint.y));
	float opacity = COLOR.a;
	// Years of tyres and dust: old paint is grey and blotched, so a crossing does not glow white on
	// the dark road. A repaired street gets clean paint back, lightly worn.
	float dust = paint_wear(site * 0.11 + 3.7) * 0.65 + paint_wear(site * 0.53) * 0.35;
	vec3 aged = mix(vec3(0.50, 0.475, 0.43), vec3(0.27, 0.25, 0.225), dust);
	if (close > 0.0 && v_repair < 1.0) {
		// A stripe is about five times as long as it is wide. Thin the
		// outer few centimetres and leave scattered gaps in the pigment.
		float edge = min(5.0 * (1.0 - abs(UV2.x)), 1.0 - abs(UV2.y));
		float wear = paint_wear(site);
		float rim = (1.0 - smoothstep(0.0, 0.25, edge)) * smoothstep(0.15, 0.72, wear);
		float chips = smoothstep(0.67, 0.91, wear);
		opacity *= 1.0 - close * max(0.84 * rim, 0.72 * chips);
	}
	ALBEDO = pigment * COLOR.rgb * mix(aged, vec3(0.80 - 0.20 * dust), v_repair);
	ROUGHNESS = mix(0.85, 0.59, v_repair);
	ALPHA = mix(opacity * mix(0.95, 0.68, dust), 0.93, v_repair);
}
