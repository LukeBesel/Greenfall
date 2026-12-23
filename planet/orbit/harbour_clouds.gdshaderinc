// Verdance. A low wind-sheared stratus layer against high streaks of cirrus.
// The noise table contains pairs of consecutive slices. Wrapping the address
// before sampling keeps floating point precision at high wind offsets.
uniform sampler2D cloud_noise : repeat_enable, filter_linear;

float cloud_field(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec2 uv = mod(i.xy + vec2(37.0, 17.0) * i.z, 256.0) + f.xy;
	vec2 pair = textureLod(cloud_noise, (uv + 0.5) / 256.0, 0.0).rg;
	return mix(pair.r, pair.g, f.z);
}

// `plain` over 0 (Low, see sky_clouds): the finest layer of both counts as its mean, 18 reads a pixel for 24.
float cloud_bank(vec3 p, int plain) {
	return 0.51 * cloud_field(p) + 0.30 * cloud_field(2.13 * p.zxy + 3.5)
		+ 0.19 * (plain < 1 ? cloud_field(4.05 * p.yzx + 15.7) : 0.5);
}

float cloud_fringe(vec3 p, int plain) {
	return 0.48 * cloud_field(p) + 0.29 * cloud_field(2.07 * p.yzx + 1.83)
		+ 0.15 * cloud_field(4.27 * p.zxy + 3.61) + 0.08 * (plain < 1 ? cloud_field(8.1 * p + 5.71) : 0.5);
}

vec3 harbour_clouds(vec3 col, vec3 d, float e, float c1, float cm, float vism, float lift, int plain) {
	float altitude = length(eye_pos) - planet_r;
	if (altitude >= 520.0 || e < -0.015) {
		return col;
	}
	float sun_y = dot(sun1_dir, up_dir);
	float dawn = 1.0 - smoothstep(0.14, 0.395, sun_y);
	float daylight = smoothstep(-0.12, 0.035, sun_y);
	float near_sun = clamp(c1, 0.0, 1.0);
	float sun_side = near_sun * near_sun * near_sun;
	float lower = smoothstep(0.0, 0.21, e) * (1.0 - smoothstep(0.215, 0.60, e));
	float wet = clamp(max(rain, storm), 0.0, 1.0);
	float tint = dawn * daylight * (1.0 - wet);
	vec3 horizon = mix(vec3(1.0, 0.435, 0.21), vec3(1.0, 0.35, 0.32), smoothstep(0.04, 0.20, e));
	horizon = mix(horizon, vec3(0.25, 0.33, 0.66), smoothstep(0.11, 0.326, e));
	float core = 1.0 - smoothstep(0.960, 0.9998, near_sun);
	float high_air = 1.0 - smoothstep(240.0, 510.0, altitude);
	col = mix(col, horizon, (0.29 + 0.41 * sun_side) * tint * lower * core * high_air);

	// The high wisps drift more slowly across the view and stay visible on
	// ascent. Both decks fade before the ship crosses their respective shells.
	vec3 wind = vec3(0.35, 0.12, 0.26) * cloud_t;
	vec3 high = eye_pos + d * cloud_shell_t(d, planet_r + 520.0) + wind * 2.0;
	vec3 vq = high * vec3(0.0035, 0.010, 0.009);
	float veil = cloud_bank(vq * 0.75, plain);
	float streak = cloud_fringe(vq + up_dir * e * 32.0, plain);
	float gauze = smoothstep(0.31, 0.69, veil) * smoothstep(0.4, 0.70, streak);
	vec3 cirrus = mix(vec3(0.95, 0.98, 1.0), vec3(1.0, 0.53, 0.37), dawn);
	cirrus = mix(vec3(0.12, 0.14, 0.29), cirrus, daylight);
	col = mix(col, cirrus, gauze * (0.24 + 0.14 * dawn) * smoothstep(0.015, 0.20, e)
		* core * high_air * (1.0 - wet) * smoothstep(0.04, 0.5, clouds));
	if (altitude >= 130.0 || clouds + wet < 0.01) {
		return col;
	}

	// Warp the body of the bank. Let the fringe slip past the large billows
	// so that the silhouette changes slowly as each cloud crosses the sun.
	vec3 hit = eye_pos + d * cloud_shell_t(d, planet_r + 136.0);
	vec3 q = (hit + wind) * (cloud_scale / 350.0);
	vec3 fine = q * 5.6 + wind * 0.004;
	q += vec3(0.225, 0.155, 0.24) * (cloud_field(q * 1.4 + 1.8) - 0.5)
		+ 0.08 * (cloud_field(q * 5.1 + 5.0) - 0.5);
	float broad = cloud_bank(q, plain);
	float ed = cloud_fringe(fine, plain);
	float n = broad + 0.382 * (ed - 0.5) + 0.11 * (cloud_field(q * 2.72 + vec3(2.7, 4.1, 1.9)) - 0.5);
	float edge = mix(mix(0.844, 0.265, clouds), 0.17, wet);
	float density = n - edge;
	float cover = (1.0 - smoothstep(56.0, 130.0, altitude)) * smoothstep(-0.082, 0.105, density)
		* smoothstep(-0.015, 0.105, e) * smoothstep(0.01, 0.09, clouds + wet);
	if (cover < 0.001) {
		return col;
	}

	// Read toward the light to distinguish sun-facing edges from a dense
	// shadowed base. The low sun can pass through a thin edge.
	vec3 u = normalize(hit);
	vec3 light = sun1_dir - u * dot(sun1_dir, u);
	float above = cloud_bank(q + 0.18 * light, plain);
	float fringe = cloud_fringe(fine + 0.32 * light, plain);
	float depth = max(0.0, density);
	float sunward = smoothstep(-0.18, 0.23, 1.5 * (broad - above) + 0.72 * (ed - fringe) + 0.03);
	float brighten = exp(-depth * 8.0) * (0.33 + 0.67 * sunward);
	float trans = exp(-depth * 11.0 - 2.0 * max(0.0, above - edge));
	vec3 cool = mix(vec3(0.52, 0.61, 0.73), vec3(0.195, 0.238, 0.415), dawn);
	vec3 base = mix(cool, vec3(0.58, 0.35, 0.48), 0.21 * sun_side * dawn);
	vec3 rim = mix(vec3(0.98, 1.0, 1.0), vec3(1.09, 0.485, 0.27), dawn);
	vec3 warm = mix(base, rim, brighten);
	warm += rim * (0.048 + 0.25 * sun_side) * trans;
	warm += vec3(0.11, 0.035, 0.024) * smoothstep(0.1, 0.25, e) * dawn * sun_side;
	warm += vec3(1.0, 0.53, 0.20) * exp((near_sun - 1.0) * 25.0) * (trans * 0.57 + 0.26 * sunward + 0.10);
	vec3 moonlit = vec3(0.076, 0.09, 0.14) * lift * (0.75 + 0.52 * sunward + 0.38 * vism * max(0.0, cm));
	vec3 cc = mix(moonlit, warm, daylight);
	cc = mix(cc, mix(vec3(0.38, 0.43, 0.56), vec3(0.66, 0.69, 0.75), brighten) * (0.27 + 0.73 * day), rain * 0.8);
	cc = mix(cc, dust * (0.33 + 0.56 * day), storm * 0.6);
	cover *= mix(0.84, 1.0, smoothstep(0.0, 0.33, e));
	return mix(col, cc, cover * mix(0.92, 0.99, clarity));
}
