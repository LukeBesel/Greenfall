shader_type spatial;
// Foreground salvage, lit by the same sky and sun as the landing deck.
// Local coordinates keep the printed details attached during a pickup.
// Packed albedo, normal and ORM maps come from the original junk kit.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic;
uniform vec4 albedo : source_color = vec4(1.0);
uniform int profile = 0;
uniform vec3 box_center = vec3(0.0);
uniform vec3 box_half = vec3(0.25);
uniform vec3 dust : source_color = vec3(0.33, 0.30, 0.26);
uniform vec3 dirt : source_color = vec3(0.085, 0.075, 0.065);
uniform float dirt_h = 0.1;
uniform float sat = 1.0;
uniform float val = 0.9;
uniform float dust_amt = 0.06;
uniform float ao_mix = 1.0;

varying vec3 p;
varying float height_m;
varying float detail;

void vertex() {
	p = VERTEX;
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 up = dot(origin, origin) > 1.0 ? normalize(origin) : vec3(0.0, 1.0, 0.0);
	mat3 basis = mat3(MODEL_MATRIX);
	// A prop hidden with no size has no up of its own: normalize() of that gave NaN corners.
	vec3 local_up = up * basis;
	local_up *= inversesqrt(max(dot(local_up, local_up), 1e-12));
	float scale_m = max(length(basis[0]), 0.001);
	height_m = (dot(p - box_center, local_up) + dot(abs(local_up), box_half)) * scale_m;
	detail = 1.0 - smoothstep(11.0, 28.0, distance(origin, CAMERA_POSITION_WORLD));
	if (profile == 1 && p.z > 0.178 && p.z < 0.192 && NORMAL.z > 0.9) {
		NORMAL = normalize(NORMAL + vec3((p.xy - vec2(0.0, 0.225)) * 1.1, 0.0));
	}
	VERTEX -= local_up * (0.012 / scale_m);
}

// Feather ink edges at play-camera distance. The smaller marks wash out
// with distance before their period drops below a pixel.
float stripe(float x, float half_width, float aa) {
	return 1.0 - smoothstep(half_width - aa, half_width + aa, abs(x));
}

void fragment() {
	vec3 baked = texture(albedo_tex, UV).rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	vec3 normal_sample = texture(normal_tex, UV).rgb;
	float aa = max(0.0005, length(fwidth(p)) * 0.4);
	// Preserve the pale aluminium, lettering and worn edges under a site tint.
	vec3 col = baked * mix(vec3(1.0), albedo.rgb, 0.41);
	float rough = clamp(orm.g, 0.26, 0.94);
	float metal = orm.b;
	float cavity = mix(1.0, orm.r, ao_mix);
	// Take wear from the filtered crease and roughness maps. A separate
	// millimetre-scale noise pattern shimmered on small picked-up objects.
	float resolved = detail * (1.0 - smoothstep(0.003, 0.02, aa));
	float normal_depth = 0.72 * resolved;
	float wear = mix(0.5, dot(orm.rg, vec2(0.4, 0.6)), resolved * 0.45);
	if (COLOR.a > 0.1) {
		// Additional circuit boards and wiring have a vertex finish.
		col = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
		rough = COLOR.a;
		metal = 0.05;
		normal_depth = 0.0;
		cavity = 0.88;
	} else if (profile == 1) {
		// Restore the curved face of the dead tube across the central bake
		// hole. A star fracture catches daylight but the tube never emits.
		vec2 g = p.xy - vec2(0.0, 0.225);
		if (p.z > 0.178 && abs(g.x) < 0.151 && abs(g.y) < 0.114) {
			vec2 q = g - vec2(0.055, -0.032);
			float fracture = min(abs(q.y + q.x * 0.38 + abs(q.x) * 0.18),
				abs(q.x - q.y * 0.42 + abs(q.y) * 0.22));
			float crack = stripe(fracture, 0.0014, aa) * (1.0 - smoothstep(0.02, 0.145, length(q)));
			col = vec3(0.053, 0.081, 0.087) + baked * 0.18 + vec3(crack * detail * 0.38);
			rough = 0.22 + wear * 0.12;
			cavity = 0.88;
			normal_depth = 0.15;
		}
	} else if (profile == 2 || profile == 3 || profile == 4 || profile == 5) {
		// Worn shipping labels on the broad faces, outside the box's flap.
		float side = profile == 2 ? 0.095 : (profile == 3 ? 0.15 : 0.19);
		float depth = profile == 2 ? 0.24 : (profile == 3 ? 0.2 : 0.25);
		vec2 st = vec2(abs(p.x) > side - 0.003 ? p.z : p.x, p.y);
		if (profile == 5) {
			st = vec2(p.x, p.z + 0.15);
		}
		st -= vec2(-0.025, profile == 2 ? 0.29 : 0.15);
		st.y += st.x * 0.09;
		float outer = (abs(p.x) >= side - 0.003 || abs(p.z) >= depth - 0.003) ? 1.0 : 0.0;
		if (profile == 5) {
			outer = smoothstep(0.025, 0.08, p.y);
		}
		float sticker = stripe(st.x, 0.061, aa) * stripe(st.y, 0.037, aa) * outer;
		float bar = stripe(st.y - 0.014, 0.009, aa) * stripe(st.x, 0.052, aa);
		float code = stripe(st.y + 0.014, 0.011, aa) * stripe(st.x, 0.05, aa);
		float marks = mix(0.45, step(0.5, fract(st.x * 75.0)), 1.0 - smoothstep(0.002, 0.006, aa));
		vec3 paper = mix(vec3(0.82, 0.755, 0.605), vec3(0.16, 0.22, 0.20), bar + code * marks);
		col = mix(col, paper, sticker * (0.52 + 0.42 * wear) * detail);
		rough = mix(rough, 0.75, sticker);
		metal *= 1.0 - sticker;
	} else if (profile == 6) {
		// Pale PET with pressed ribs, faded blue sleeve and threaded cap.
		float sleeve = stripe(p.y - 0.104, 0.038, aa);
		float cap = smoothstep(0.223 - aa, 0.223 + aa, p.y);
		float seam = stripe(p.y - 0.088 + p.x * 0.27, 0.007, aa);
		float ribs = cos(p.y * 315.0) * (1.0 - smoothstep(0.003, 0.008, aa));
		col = mix(vec3(0.31, 0.43, 0.46) + col * 0.42 + vec3(ribs * 0.065),
			mix(vec3(0.036, 0.26, 0.39), vec3(0.85, 0.83, 0.68), seam), sleeve);
		col = mix(col, vec3(0.021, 0.21, 0.40), cap);
		rough = mix(0.23, 0.48, max(sleeve, cap));
		metal = 0.0;
	} else if (profile == 7) {
		// Bare aluminium at both ends of a dented, red enamel drink can.
		float rim = 1.0 - stripe(p.y - 0.060, 0.046, aa);
		float band = stripe(p.y - 0.055 + p.x * 0.34, 0.010, aa);
		col = mix(mix(col, vec3(0.63, 0.084, 0.045), 0.58), vec3(0.79, 0.75, 0.65), band);
		col = mix(col, vec3(0.60, 0.60, 0.56), rim);
		metal = mix(0.21, 0.74, rim);
		rough = 0.30 + wear * 0.14;
	} else if (profile == 8) {
		// Two columns of faded ink on the top newspaper.
		vec2 news = p.xz + vec2(p.z, -p.x) * 0.18;
		float ink = stripe(abs(news.x) - 0.046, 0.038, aa) * stripe(news.y, 0.107, aa);
		float lines = 0.55 + 0.36 * cos(news.y * 325.0) * (1.0 - smoothstep(0.002, 0.008, aa));
		col *= 1.0 - ink * lines * detail * 0.68;
	}

	float stain = 1.0 - smoothstep(0.0, dirt_h, height_m + dirt_h * (wear - 0.5));
	float wet = 1.0 - smoothstep(0.0, dirt_h * 0.4, height_m);
	float lightness = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(lightness), col, sat) * val;
	col = mix(col, dust, dust_amt * (0.6 + 0.8 * wear));
	col = mix(col, dirt, stain * 0.58);
	// The low sun can erase the seam on a pale carton or a printed page.
	col *= 1.0 - 0.22 * smoothstep(OUTPUT_IS_SRGB ? 0.54 : 0.26, 1.0, max(col.r, max(col.g, col.b)));
	ALBEDO = col * mix(0.58, 1.0, smoothstep(-0.01, 0.063, height_m));
	ROUGHNESS = mix(0.76, mix(max(rough, 0.34), 0.40, wet * 0.7), resolved);
	METALLIC = metal * (1.0 - stain * 0.68) * mix(0.25, 1.0, resolved);
	SPECULAR = mix(0.16, 0.4, resolved);
	AO = cavity * (1.0 - 0.4 * wet);
	NORMAL_MAP = normal_sample;
	NORMAL_MAP_DEPTH = normal_depth;
}
