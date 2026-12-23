shader_type spatial;
// One material for all grades of salvaged hardware. The vertex palette
// travels with the object during the scoop. UV is the original print atlas,
// UV2 contains edge wear and the height of each vertex above the base.
render_mode diffuse_burley;
uniform sampler2D transfers : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D patina : filter_linear_mipmap, repeat_enable;
uniform sampler2D corrosion : source_color, filter_linear_mipmap, repeat_enable;
// The same ground colours as the scans round them (data/junk_looks.json "ground").
uniform vec3 dust : source_color = vec3(0.33, 0.30, 0.26);
uniform vec3 dirt : source_color = vec3(0.085, 0.075, 0.065);
uniform vec3 far_mean : source_color = vec3(0.17, 0.155, 0.135);
varying vec3 local;
varying float v_top;  // 1 on what faces the sky
varying float v_far;
varying float near_k;

void vertex() {
	local = VERTEX;
	vec3 origin = MODEL_MATRIX[3].xyz;
	if (COLOR.a > 8.5 / 255.0) {
		// Reuse the sack's actual fullness. This ratio is unchanged by
		// camera distance, pickup spin and the uniform shrink as it flies.
		float loft = length(MODEL_MATRIX[1].xyz) / max(length(MODEL_MATRIX[0].xyz), 0.0001);
		if (COLOR.a < 9.5 / 255.0) {
			vec3 dye = loft < 0.65 ? vec3(0.23, 0.38, 0.39) :
			           loft < 0.77 ? vec3(0.44, 0.44, 0.28) :
			           loft < 0.89 ? vec3(0.62, 0.32, 0.18) : vec3(0.49, 0.26, 0.22);
			COLOR.rgb = dye * (0.95 * COLOR.r + 0.45 * COLOR.g);
			// Salt fades the stretched hem. Damp corners keep their dye.
			float hem = smoothstep(0.17, 0.3, UV2.y);
			COLOR.rgb = mix(COLOR.rgb * (0.88 + 0.12 * hem), vec3(0.72, 0.61, 0.44), 0.17 * hem);
		} else {
			// A red or brass cap stays distinct from the jug.
			bool cap = COLOR.g < 0.45;
			if (loft < 0.65) {
				COLOR.rgb = cap ? vec3(0.71, 0.49, 0.22) : vec3(0.58, 0.55, 0.43);
			} else if (loft > 0.89) {
				COLOR.rgb = cap ? vec3(0.79, 0.74, 0.59) : vec3(0.63, 0.42, 0.24);
			}
			COLOR.a = 5.0 / 255.0;
		}
	}
	near_k = 1.0 - smoothstep(9.0, 23.0, distance(origin, CAMERA_POSITION_WORLD));
	vec3 up = dot(origin, origin) > 400.0 ? normalize(origin) : vec3(0., 1., 0.);
	// The same 12 mm seat as the flood litter that shares these pickups.
	float d = distance(origin, CAMERA_POSITION_WORLD);
	v_far = smoothstep(9.0, 48.0, d);
	v_top = dot(normalize(mat3(MODEL_MATRIX) * NORMAL + vec3(1e-9)), up);
	// A piece hidden with no size has no up of its own: normalize() of that gave NaN corners.
	vec3 seat = up * mat3(MODEL_MATRIX);
	VERTEX -= seat * inversesqrt(max(dot(seat, seat), 1e-12)) * (0.012 / max(0.001, length(MODEL_MATRIX[0].xyz)));
}

void fragment() {
	int finish = int(COLOR.a * 255.0 + 0.5);
	vec3 base = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	vec4 ink = vec4(0.0);
	if (UV.x > 0.0) { ink = texture(transfers, UV); }
	vec3 c = mix(base, ink.rgb, ink.a);
	float metal = 0.12;
	float rough = 0.52;
	float glow = 0.0;
	if (finish == 1) { metal = 0.6; rough = 0.39; } // exposed metal
	if (finish == 2 || finish == 9) { metal = 0.0; rough = 0.8; }  // rubber, soil, paper, canvas
	if (finish == 3) { metal = 0.54; rough = 0.32; } // copper
	if (finish == 4) { glow = 0.34; rough = 0.26; } // phosphor, charged cells
	if (finish == 5) { rough = 0.43; } // amber cassette case
	if (finish == 6) { metal = 0.34; rough = 0.22; } // glass edges
	if (finish == 7) { metal = 0.0; rough = 0.73; } // wood
	if (finish == 8) { metal = 0.0; rough = 0.69; } // ferns
	if (near_k > 0.0 && finish != 4 && finish != 8) {
		// Mipmapped paint damage stays in object space and never sparkles
		// against an outline. Broad oxidation remains in the middle distance.
		vec2 q = local.xy + local.z * vec2(0.31, -0.77);
		vec3 arm = texture(patina, q * 0.7 + 0.17).rgb;
		vec3 rust = texture(corrosion, q * 0.7 + 0.17).rgb;
		float worn = OUTPUT_IS_SRGB ? rust.b : pow(rust.b, 0.45);
		float resolved = near_k * (1.0 - smoothstep(0.008, 0.047, length(fwidth(local))));
		float wear = (1.0 - smoothstep(0.088, 0.32, worn - UV2.x * 0.16)) * resolved;
		c *= mix(1.0, clamp(arm.r * 0.76 + worn * 0.465, 0.52, 1.07), resolved);
		if (finish == 9) {
			// Reuse the existing patina map for dark creases and rubbed dye.
			c *= mix(1.0, clamp(0.44 + 0.7 * arm.r - 0.21 * wear, 0.52, 1.0), resolved);
		}
		if (finish == 0 || finish == 1) {
			c = mix(c, rust * vec3(0.71, 0.57, 0.47), wear * (0.66 + 0.29 * UV2.x) * (1.0 - ink.a));
			rough += 0.16 * wear;
		}
		if (finish == 6 || finish == 5) {
			float rim = pow(max(0.0, 1.0 - abs(dot(NORMAL, VIEW))), 3.0);
			c += (0.27 * rim + 0.055 * UV2.x) * near_k;
		}
	}
	// Years in the open: paint and plastic have faded, dust lies on what faces the sky, dirt has
	// climbed from the ground. Lit cells and dials keep their colour.
	float mottle = near_k > 0.0 ? texture(patina, (local.xz + local.y * vec2(0.43, 0.61)) * 1.3).g : 0.5;
	float grey = dot(c, vec3(0.299, 0.587, 0.114));
	float keep = finish == 4 ? 0.95 : finish == 7 ? 0.8 : 0.56;
	c = mix(vec3(grey), c, keep - (finish == 4 ? 0.0 : 0.16 * v_far)) * (finish == 4 ? 1.0 : 0.84);
	if (finish != 4) {
		c = mix(c, dust, clamp(0.10 + 0.36 * smoothstep(0.1, 0.9, v_top) * (0.35 + 1.1 * mottle), 0.0, 0.5));
		c = mix(c, dirt, (1.0 - smoothstep(0.0, 0.13, UV2.y + (mottle - 0.5) * 0.12)) * 0.62);
		c = mix(c, far_mean, v_far * 0.45);
		rough = max(rough, mix(0.42, 0.7, mottle));
	}
	float ground = smoothstep(0.0, 0.16, UV2.y);
	c *= 0.56 + 0.44 * ground;
	// Off-white labels remain readable where the morning sun hits head-on.
	c *= 1.0 - 0.2 * smoothstep(OUTPUT_IS_SRGB ? 0.62 : 0.34, 1.0, max(c.r, max(c.g, c.b)));
	c = mix(c * 0.78, c, near_k);
	ALBEDO = c;
	ROUGHNESS = mix(max(0.65, rough), rough, near_k);
	METALLIC = metal * (0.52 + 0.48 * near_k);
	SPECULAR = mix(0.1, finish == 5 ? 0.15 : 0.34, near_k);
	EMISSION = c * glow * near_k;
}
