shader_type spatial;
// Each face has its own UV chart. Crooked layers of folded waste run
// through the press, with larger pieces still recognisable on the top.
render_mode depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 color_a : source_color = vec4(0.55, 0.52, 0.5, 1.0);
uniform vec4 color_b : source_color = vec4(0.45, 0.43, 0.4, 1.0);
uniform vec4 color_c : source_color = vec4(0.35, 0.33, 0.3, 1.0);
uniform vec4 fleck : source_color = vec4(0.7, 0.4, 0.2, 1.0);
// JunkCube.SCRAP order. Unidentified contents use folded packaging.
uniform vec3 kinds = vec3(-1.0);
uniform float mix_b = 0.35;
uniform float mix_c = 0.15;
uniform float perfect = 0.0;
uniform float seed = 0.0;
uniform float flash = 0.0;
uniform sampler2D detail_nrm : hint_normal, filter_linear_mipmap, repeat_enable;

varying vec3 lp;

vec3 pick(vec2 id) {
	vec3 p = fract(id.xyx * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.xxy + p.yzz) * p.zyx);
}

float line(float distance_to_line, float half_width, float aa) {
	return 1.0 - smoothstep(half_width - aa, half_width + aa, abs(distance_to_line));
}

// Keep printed labels and wire at the same exposure as the swatches on
// Compatibility (sRGB) and Forward+ (linear).
vec3 paint(vec3 rgb) {
	return OUTPUT_IS_SRGB ? rgb : rgb * rgb;
}

void vertex() {
	lp = VERTEX;
}

void fragment() {
	float px = max(fwidth(UV.x), fwidth(UV.y));
	float detail = 1.0 - smoothstep(0.009, 0.039, px);
	float layers = 1.0 - smoothstep(0.032, 0.105, px);
	float aa = clamp(px * 2.8, 0.009, 0.28);
	float face = UV2.x;
	float offset = seed + face * 6.83;
	bool lid = face > 1.5 && face < 3.5;
	vec2 crease = texture(detail_nrm, UV * 0.92 + fract(offset)).xy - 0.5;
	vec2 paper = UV + crease * 0.012;
	// The ram bows long pieces and pinches them under the folded steel.
	float tie = min(abs(abs(lp.x) - 0.25), abs(lp.z));
	float bulge = smoothstep(0.014, 0.117, tie);
	float y = paper.y * (lid ? 4.7 : 7.5) + offset;
	y += 0.165 * sin(paper.x * 6.0 + offset + paper.y * 4.3) + 0.14 * sin(y * 2.31 + paper.x * 3.23);
	y += 0.061 * sin(17.0 * paper.x + offset) + 0.19 * bulge * (paper.y - 0.5);
	vec3 row = pick(vec2(floor(y), floor(offset * 4.0)));
	float x = paper.x * (1.76 + row.x * 2.42) + row.y * 6.0 + (row.z - 0.5) * fract(y) * 0.58;
	vec3 piece = pick(floor(vec2(x, y)) + floor(offset));
	vec2 p = fract(vec2(x, y)) - 0.5;
	vec2 edge = 0.5 - abs(p);
	vec2 fold = edge - vec2(0.14, 0.22) * max(0.0, abs(p.x) + abs(p.y) - 0.62);
	float lip = min(fold.x * 1.8, fold.y);
	float cavity = 1.0 - smoothstep(-aa, 0.14 + aa, lip);
	float ridge = line(lip - 0.13, 0.033, aa);

	// Saved swatches still control the dominant, mixed and pure loads.
	int idx = piece.x < mix_b ? 1 : (piece.x < mix_b + mix_c ? 2 : 0);
	float kind = kinds[idx];
	vec3 col = idx == 1 ? color_b.rgb : (idx == 2 ? color_c.rgb : color_a.rgb);
	float metal = 0.04;
	float gloss = 0.0;
	float fold_line = p.y - (piece.z - 0.5) * p.x * 0.79;
	vec3 ink = piece.z < 0.31 ? paint(vec3(0.47, 0.157, 0.087)) : (piece.z < 0.62 ? paint(vec3(0.089, 0.225, 0.247)) : fleck.rgb);
	float split = line(fold_line + (piece.y - 0.5) * 0.39, 0.026, aa) * detail;
	if (kind == 0.0 || kind == 1.0) {
		// Crushed tin: rolled edges and scuffed printed wrappers.
		// A torn bottle label leaves the narrower ribbing exposed.
		float tin = 1.0 - kind;
		float rim = line(abs(p.x) - 0.402, 0.033, aa);
		float printed = line(p.x + (piece.z - 0.5) * 0.44, 0.112 + 0.16 * piece.y, aa);
		col = mix(col, ink, printed * 0.74 * step(0.26, piece.y));
		col = mix(col, paint(vec3(0.58, 0.535, 0.439)), rim * (0.28 + 0.5 * tin));
		float rib = line(abs(p.x + 0.151) - 0.125, 0.019, aa);
		col *= 1.0 - 0.3 * split - detail * (0.28 - 0.13 * tin) * rib;
		metal = tin * (0.26 + rim * 0.28);
		gloss = 0.43 + 0.3 * tin;
	} else if (kind == 4.0) {
		// Electronics break into different layers of the scrapped device.
		if (piece.z < 0.36) {
			// Insulated lead, torn off at the casing.
			float lead = p.y - 0.23 * sin(6.1 * p.x + piece.y * 5.4);
			float wire = line(lead, 0.074, aa);
			col = mix(col * 0.71, paint(vec3(0.57, 0.258, 0.076)), wire * 0.83);
			col *= 1.0 - detail * 0.52 * line(lead - 0.157, 0.057, aa);
			metal = wire * 0.3;
		} else if (piece.z < 0.72) {
			// Black moulded housing with vent slots and a serial plate.
			float vent = line(fract(p.x * 7.0) - 0.5, 0.23, aa * 2.0) * step(p.x, 0.0);
			float label = line(p.x - 0.218, 0.12, aa) * line(p.y + 0.071, 0.137, aa);
			col = mix(col * vec3(0.65, 0.61, 0.69), paint(vec3(0.51, 0.49, 0.39)), label);
			col *= 1.0 - 0.52 * vent * detail;
		} else {
			// Broken board and short rows of exposed contacts.
			col = mix(col, paint(vec3(0.064, 0.203, 0.145)), 0.63);
			vec2 chip = abs(p - vec2(piece.y * 0.34 - 0.19, 0.03));
			float body = line(max(chip.x, chip.y * 0.67), 0.16, aa);
			float pins = line(fract(p.y * 5.0) - 0.5, 0.23, aa * 2.0) * line(chip.x - 0.207, 0.049, aa);
			col = mix(col, paint(vec3(0.071, 0.075, 0.067)), body);
			col = mix(col, paint(vec3(0.59, 0.353, 0.124)), pins * detail);
		}
	} else if (kind == 2.0 || kind == 3.0) {
		// Smoked green cullet or a strip of old tyre tread.
		float notch = line(fract((p.x + abs(p.y) * 0.3) * 4.0) - 0.5, 0.12, aa);
		if (kind == 2.0) {
			col = mix(col, paint(vec3(0.083, 0.206, 0.146)), 0.5);
			col += paint(vec3(0.16, 0.215, 0.19)) * line(fold_line - 0.09, 0.033, aa) * detail;
			gloss = 0.81;
		} else {
			col *= 1.18 - 0.58 * notch * detail;
		}
	} else {
		// Kraft, torn paper edges and a piece of a taped shipping label.
		col = mix(col, paint(vec3(0.43, 0.296, 0.166)), kind == 5.0 ? 0.48 : 0.18);
		col = mix(col, paint(vec3(0.54, 0.47, 0.328)), line(p.x - 0.04, 0.146, aa) * step(0.42, piece.z) * 0.82);
		float double_fold = line(abs(p.y) - 0.31, 0.026, aa) * step(piece.y, 0.37);
		col *= 1.0 - 0.32 * split - 0.24 * double_fold * detail;
	}
	col *= (0.63 + piece.y * 0.46) * (1.0 - 0.54 * cavity + ridge * detail * 0.17);
	col *= 1.0 + clamp(fold_line, -0.47, 0.47) * 0.48;
	vec3 far_tint = mix(mix(color_a.rgb, color_b.rgb, mix_b), color_c.rgb, mix_c);
	col = mix(far_tint * 0.68, col, layers);
	col *= mix(0.61, 1.0, smoothstep(0.013, 0.063 + px, tie));
	col *= mix(0.69, 1.0, smoothstep(-0.52, 0.19, lp.y));
	ALBEDO = mix(col, vec3(1.0), flash * 0.6);
	// The UV charts carry real tangents. Roll the lips into each joint.
	vec2 bump = crease * 0.51 + sign(p) * (1.0 - smoothstep(vec2(0.02), vec2(0.22), fold)) * 0.106;
	NORMAL_MAP = vec3(0.5 + bump * layers, 1.0);
	METALLIC = metal * layers;
	ROUGHNESS = clamp(0.86 - gloss * layers * 0.41 + cavity * 0.09, 0.48, 1.0);
	SPECULAR = 0.35;
	EMISSION = vec3(1.0, 0.8, 0.45) * perfect * 0.04 + vec3(flash * 0.3);
}
