shader_type spatial;
// [art3] A junk piece in the field (planet/junk_looks.gd): the scans' and the junk kit's maps, plus
// what makes a piece sit in the ground instead of on it, whatever pose it lies in:
// - `v_h` is the height of each point above the piece's lowest point along the planet's up
//   (the model box and the instance transform give it; no per-instance data needed);
// - contact darkening low on the piece, dirt climbing from the ground with a ragged edge, a damp
//   dark band at the very bottom (lower roughness), and a slight sink into the ground;
// - age: colour pulled toward a dusty neutral (per model, data/junk_looks.json "tone").
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform vec4 albedo : source_color = vec4(1.0);
uniform float normal_scale = 1.0;
uniform float roughness_mul = 1.0;
uniform float metallic_mul = 1.0;
uniform float ao_mix = 0.0;  // 1: the ORM map's red channel is ambient occlusion
uniform vec3 box_center = vec3(0.0);
uniform vec3 box_half = vec3(0.25);
uniform float sat = 0.8;  // tone: saturation kept
uniform float val = 0.9;  // tone: value kept
uniform vec3 dust : source_color = vec3(0.34, 0.31, 0.27);
uniform float dust_amt = 0.12;
uniform vec3 dirt : source_color = vec3(0.09, 0.08, 0.07);
uniform float dirt_h = 0.10;  // metres the dirt climbs
uniform float sink = 0.012;  // metres into the ground
uniform vec3 far_mean : source_color = vec3(0.17, 0.155, 0.135);  // far away the colour leans to the field's mean
uniform float far_from = 12.0;
uniform float far_to = 56.0;
uniform float far_amt = 0.45;
uniform int finish = 0; // JunkLooks.Finish
uniform vec3 ink : source_color = vec3(0.36, 0.43, 0.395);
// Bit 8: Low reads no relief map where it has faded out (systems/low_saves.gd, "relief").
global uniform int low_saves;

varying float v_h;
varying vec3 v_lp;
varying float v_far;
varying float v_close;
varying vec3 v_finish; // sack dye or the sides that receive shipping labels

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 up_w = dot(origin, origin) > 1.0 ? normalize(origin) : vec3(0.0, 1.0, 0.0);  // off the globe (previews): plain up
	mat3 m3 = mat3(MODEL_MATRIX);
	float sc = max(length(up_w * m3), 0.001);
	vec3 up_l = (up_w * m3) / sc;
	v_h = (dot(VERTEX - box_center, up_l) + dot(abs(up_l), box_half)) * sc;
	v_lp = VERTEX;
	float d = distance(origin, CAMERA_POSITION_WORLD);
	v_far = smoothstep(far_from, far_to, d) * far_amt;
	v_close = 1.0 - smoothstep(9.0, 36.0, d);
	if (finish == 3 || finish == 4 || finish == 5) {
		// Match the loose cans and bottles on the pavement. Average the
		// paint and suppress label highlights when narrower than a pixel.
		float radius = min(box_half.x, box_half.z) * sc;
		float pixels = radius * VIEWPORT_SIZE.y * abs(PROJECTION_MATRIX[1].y) / max(d, 0.01);
		float tiny = (1.0 - smoothstep(2.3, 6.5, pixels)) * smoothstep(7.0, 14.0, d);
		v_close *= 1.0 - tiny;
		v_far = max(v_far, tiny * 0.55);
	}
	VERTEX -= up_l * (sink / sc);
	// The height-to-width ratio survives re-batching, the bite's uniform
	// shrink and the spin in flight. A position hash would flicker in flight.
	v_finish = vec3(0.0);
	if (finish == 1 || finish == 2) {
		float loft = length(m3[1]) / max(length(m3[0]), 0.0001);
		vec3 fabric = loft < 0.66 ? vec3(0.325, 0.405, 0.405) :
			(loft < 0.77 ? vec3(0.51, 0.44, 0.325) :
			(loft < 0.89 ? vec3(0.235, 0.305, 0.385) : vec3(0.215, 0.22, 0.23)));
		v_finish = OUTPUT_IS_SRGB ? fabric : fabric * fabric;
	} else if (finish == 6 || finish == 7 || finish == 10) {
		// Print opposite outer panels only. Each cavity has its own inward
		// normals just millimetres from the front surface in the kit.
		vec3 facing = NORMAL * sign(v_lp - box_center);
		v_finish = smoothstep(vec3(0.18), vec3(0.82), facing);
	}
}

float h31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float band(float d, float radius, float aa) {
	return 1.0 - smoothstep(radius - aa, radius + aa, abs(d));
}

void fragment() {
	vec4 a = texture(albedo_tex, UV) * albedo;
	vec3 orm = texture(orm_tex, UV).rgb;
	vec3 c = a.rgb;
	float rough = orm.g * roughness_mul;
	float metal = orm.b * metallic_mul;
	float normal_weight = 1.0;
	// Use the same wear field as the dirt. Ignore the highest frequency
	// once its flecks become subpixel, including on the welded far meshes.
	float pixel = max(length(dFdx(v_lp)), length(dFdy(v_lp)));
	float resolved = v_close * (1.0 - smoothstep(0.012, 0.052, pixel));
	float n = 0.5;
	float dust_variation = 0.0;
	if (resolved > 0.0) {
		dust_variation = 0.8 * resolved * (vnoise(v_lp * 9.0) - 0.5);
		n = mix(n, vnoise(v_lp * 23.0), resolved);
	}
	if (finish != 0) {
		// Coordinates within the fitted piece, independent of kit scale.
		vec3 p = 0.5 + 0.5 * (v_lp - box_center) / max(box_half, vec3(0.001));
		float aa = clamp(max(fwidth(p.x), fwidth(p.y)) * 0.38, 0.003, 0.22);
		vec3 paper = OUTPUT_IS_SRGB ? vec3(0.76, 0.69, 0.55) : vec3(0.55, 0.45, 0.29);
		float wear = smoothstep(0.19, 0.48, n);
		if (finish == 1) {
			// The scan is nearly black. Keep its scuffs and the contents
			// showing through the plastic, with a cord at the gathered neck.
			float cord = band(p.y - 0.915, 0.016, aa);
			c = c * 0.60 + v_finish * (0.52 + 0.54 * n);
			c = mix(c, paper, cord * v_close * 0.78);
			rough = mix(0.44, 0.69, n);
			metal = 0.0;
		} else if (finish == 2) {
			// A folded bundle held together with two faded webbing straps.
			float strap = band(abs(p.x - 0.5 + p.z * 0.06) - 0.225, 0.023, aa);
			c = mix(c, v_finish * (0.75 + n * 0.44), 0.57);
			c = mix(c, paper * 0.57, strap * v_close * wear);
			rough = 0.69;
		} else if (finish == 3 || finish == 4) {
			// Worn enamel and exposed metal on a drink can, a torn paper
			// label on a rusty food tin. Keep areas of bare scan visible.
			float body = band(p.y - 0.5, finish == 3 ? 0.38 : 0.29, aa);
			float stripe = band(p.y - 0.51 + (p.x - 0.5) * 0.24, 0.073, aa);
			vec3 print_col = mix(ink, paper, stripe * v_close);
			if (finish == 4) {
				print_col = mix(paper * 0.80, ink, stripe * v_close);
				body *= smoothstep(0.28, 0.53, n) * 0.79;
			} else {
				c = mix(c, vec3(0.48), (1.0 - body) * 0.64);
			}
			c = mix(c, print_col, body * wear * 0.82);
			metal = mix(0.72, 0.08, body);
			rough = mix(0.36, finish == 3 ? 0.46 : 0.76, body);
		} else if (finish == 5) {
			float sleeve = band(p.y - 0.42, 0.15, aa);
			float cap = smoothstep(0.91 - aa, 0.91 + aa, p.y);
			float stripe = band(p.y - 0.45 - p.z * 0.09, 0.034, aa);
			c = mix(c, vec3(0.37, 0.46, 0.48), 0.32);
			c = mix(c, mix(ink, paper, stripe * v_close), max(cap, sleeve) * 0.81);
			rough = mix(0.32, 0.59, sleeve);
			metal = 0.0;
		} else if (finish == 8) {
			// The curved tube poked through the atlas bake in the middle.
			// Restore cold glass across the whole inset, including that spot.
			vec2 g = p.xy - vec2(0.5, 0.593);
			float tube = band(g.x, 0.382, aa) * band(g.y, 0.306, aa) * smoothstep(0.89, 0.94, p.z);
			vec2 q = g - vec2(0.14, -0.084);
			float fracture = min(abs(q.y + q.x * 0.38 + abs(q.x) * 0.18), abs(q.x - q.y * 0.42 + abs(q.y) * 0.22));
			float crack = band(fracture, 0.004, aa) * (1.0 - smoothstep(0.05, 0.35, length(q)));
			vec3 glass = vec3(0.096, 0.151, 0.16) * (0.79 + 0.43 * n + 0.64 * g.y);
			glass += vec3(0.28 * crack * resolved);
			c = mix(c * vec3(0.74, 0.73, 0.68), OUTPUT_IS_SRGB ? glass : glass * glass, tube);
			rough = mix(rough, 0.31 + 0.12 * n, tube);
			metal = mix(metal, 0.18, tube);
			orm.r = mix(orm.r, 0.87, tube);
			normal_weight = 1.0 - tube * 0.92;
		} else if (finish == 9) {
			// The tower is turned a quarter turn in narrow jerrycan slots.
			vec3 q = box_half.x > box_half.z ? vec3(1.0 - p.z, p.y, p.x) : p;
			float front = smoothstep(0.978, 0.997, q.z) * band(q.x - 0.5, 0.39, aa);
			float bays = band(abs(q.y - 0.795) - 0.065, 0.014, aa);
			// Average the grille once a slat covers less than two pixels.
			float slat = cos(q.y * 106.0) * (1.0 - smoothstep(0.014, 0.029, fwidth(q.y)));
			float vent = band(q.y - 0.25, 0.093, aa) * (0.5 + 0.5 * slat);
			c *= vec3(0.72, 0.74, 0.71) * (1.0 - 0.78 * front * max(bays, vent) * resolved);
		} else {
			// Shipping labels on the outward panels of cartons and crates.
			vec2 face = p.xy;
			float panel = v_finish.z;
			if (finish == 6 || finish == 10) {
				c *= vec3(0.77, 0.68, 0.57);
			}
			if (finish == 10) {
				// Yellowed tape wraps over the lid and down both short ends.
				face = p.zy;
				panel = v_finish.x;
				float tape = band(p.x - 0.493 - p.z * 0.021, 0.074, aa);
				float wrapped = smoothstep(0.68, 0.71, p.y + 0.08 * n) * tape * wear;
				c = mix(c, paper * vec3(0.69, 0.58, 0.39), wrapped * 0.72);
				rough = mix(rough, 0.46, wrapped);
			}
			if (finish == 6 && box_half.y < box_half.x * 0.7) {
				face = p.xz;
				panel = v_finish.y * smoothstep(0.40, 0.54, p.y);
			}
			vec2 q = face - vec2(0.57, 0.43);
			q.y += q.x * 0.096;
			float label = band(q.x, 0.16, aa) * band(q.y, 0.105, aa);
			float mark = band(q.x, 0.125, aa) * band(q.y - 0.025, 0.027, aa);
			float barcode = band(q.y + 0.047, 0.024, aa) * (0.5 + 0.5 * cos(q.x * 144.0));
			mark += barcode * (1.0 - smoothstep(0.01, 0.022, fwidth(q.x)));
			c = mix(c, paper * (1.0 - mark * 0.72), panel * label * wear * v_close * 0.77);
		}
	}
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, sat) * val;
	c = mix(c, dust, dust_amt * (1.0 + dust_variation));
	// Start softening before the first low-preset LOD switch. Keep the painted
	// faces distinct, but bring the pale facets back into the street's range.
	float distant = 1.0 - v_close;
	float peak = max(c.r, max(c.g, c.b));
	float chalk = smoothstep(OUTPUT_IS_SRGB ? 0.32 : 0.10, OUTPUT_IS_SRGB ? 0.74 : 0.53, peak);
	c *= 1.0 - chalk * (0.13 + 0.29 * distant);
	c = mix(c, far_mean, v_far);
	// dirt from the ground up, ragged; damp and dark at the very bottom
	float climb = 1.0 - smoothstep(0.0, dirt_h * (1.0 + 0.6 * distant), v_h + (n - 0.5) * dirt_h * 0.9);
	float damp = 1.0 - smoothstep(0.0, dirt_h * 0.35, v_h + (n - 0.5) * dirt_h * 0.3);
	c = mix(c, dirt * (0.8 + 0.5 * n), climb * 0.72);
	ALBEDO = c * mix(0.4, 1.0, smoothstep(-0.01, 0.07 + distant * 0.07, v_h));
	rough = mix(rough, 0.9, climb * 0.6);
	ROUGHNESS = mix(0.86, max(0.34, mix(rough, 0.41, damp * 0.7)), resolved);
	METALLIC = metal * (1.0 - climb * 0.8) * mix(0.16, 1.0, resolved);
	SPECULAR = mix(0.11, 0.4, resolved) * (1.0 - 0.5 * climb);
	AO = mix(1.0, orm.r, ao_mix) * mix(0.55, 1.0, smoothstep(0.0, 0.09, v_h));
	float relief = normal_scale * resolved * 0.78 * normal_weight;
	NORMAL_MAP = vec3(0.5, 0.5, 1.0);
	if (relief > 0.0 || (low_saves & 8) == 0) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
	}
	NORMAL_MAP_DEPTH = relief;
}
