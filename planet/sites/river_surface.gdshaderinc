// [orbD] Lake surface on the walkable globe (planet/sites/sphere_water.gd), one mesh per water cell.
// [v4world] Owner playtest 3 #53 ("the water still doesn't look like water": flat light-cyan or dull
// blue slabs). Rewritten so it reads as water and looks the same on every renderer:
//  - body: a dark blue-green that deepens away from the shore (vertex COLOR.g: 0 at the bank,
//    1 a few cells out), lighter and see-through over the shallows (COLOR.r: 1 at the waterline);
//    murky olive-brown and nearly opaque before cleaning, clear after (`clarity`, per cell);
//  - waves: a sum of travelling sine waves in WORLD space (seamless across cells, no texture),
//    bending the normal; calmer and oilier while polluted;
//  - the sky: our own fresnel reflection of the sky's zenith/horizon colours and sun glints
//    (uniforms fed each moment from the sky material by SphereWater), added as emission. The
//    renderer's own reflection is off (SPECULAR 0): on opengl3 its radiance probe mirrored the pale
//    horizon and the lakes read as grey or cyan slabs, unlike Forward+;
//  - soft foam along the waterline, dirty scum before cleaning.
// [water] Owner: polluted vs clean at a glance, life on the shore, a great ocean. Calm, not busy:
//  - waves lapping in: 2-3 soft crests travel toward the shore along the land distance (COLOR.b,
//    metres / 32), a thin foam edge where they break, a wet swash sheen as each runs up; noise
//    bends and breaks every crest so they never read as rings or contour stripes;
//  - ocean (`sea`, per cell: 1 for the big body) deeper blue-teal, long slow swell, more open sky;
//    lakes smaller-scaled and greener;
//  - polluted: stagnant grey-green-brown, a faint oily rainbow at grazing angles, drifting yellowed
//    scum, dull reflection, almost no glints, waves damped; clean: see-through shallows over a
//    light sandy bed, rich deep colour, crisp sky and sparkle.
render_mode blend_mix, depth_draw_always, cull_back, diffuse_lambert, specular_disabled;

instance uniform float clarity = 0.0;
// [soft-edges] The clarity at the 12 vertices round the hex (SphereWater._rim_of): the mean of the
// water that meets there. COLOR.a says which one a vertex takes.
instance uniform vec4 rim_a = vec4(0.0);
instance uniform vec4 rim_b = vec4(0.0);
instance uniform vec4 rim_c = vec4(0.0);
instance uniform float sea = 0.0;  // [water] 0 lake .. 1 ocean (SphereWater._sea_of)
uniform vec3 sky_zen : source_color = vec3(0.18, 0.38, 0.75);
uniform vec3 sky_hor : source_color = vec3(0.62, 0.66, 0.66);
uniform float sky_day = 1.0;
uniform float sky_low = 0.0;  // [light] 1 with the sun on the horizon: the far water takes the warm band
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_col : source_color = vec3(1.0, 0.95, 0.85);
uniform float sun_vis = 1.0;
uniform vec3 moon_dir = vec3(0.0, -1.0, 0.0);  // [art1] the moon's path on the water
uniform float moon_vis = 0.0;
// [v5load] Per-pixel cost. The three shortest waves (1.3 m and under) and the value-noise chop
// fade out between 0.6 x ripple_far and ripple_far from the camera, where they are a few pixels
// wide or less, and are not computed past it (SphereWater sets it by preset: Low 100 m, Medium
// 250 m, High 400 m). Wave numbers and speeds are constants now (they were a division and a
// square root per wave per pixel), and the scum noise is skipped on clean water.
// [water] The shore waves and the oil film follow the same limit (the swell is two more sines).
uniform float ice = 0.0;  // [planet-world] 1: a sheet of pale ice (Rime), as the far lakes in sphere_ground.gdshader
uniform float ripple_far = 250.0;

// [water] Lakes blue-green, the ocean a deeper blue-teal; murky water grey-green with a brown cast.
const vec3 CLEAR_DEEP = vec3(0.01, 0.058, 0.07);
const vec3 CLEAR_SHALLOW = vec3(0.035, 0.165, 0.135);
const vec3 SEA_DEEP = vec3(0.004, 0.038, 0.082);
const vec3 SEA_SHALLOW = vec3(0.025, 0.155, 0.18);
const vec3 AQUA = vec3(0.06, 0.23, 0.2);  // clean shallows over a light bed: turquoise
const vec3 SAND_BED = vec3(0.3, 0.28, 0.19);  // the bed itself, right at the edge
// [first-hour] Owner: dirty water read as mud / pea soup. It is slate now: a dull grey-teal that still
// mirrors the sky (his reference: steel-blue flood water with junk afloat); the dirt shows as the
// matte film, the pale scum rafts and the missing sparkle, not as brown.
const vec3 MURKY_DEEP = vec3(0.024, 0.038, 0.054);
const vec3 MURKY_SHALLOW = vec3(0.058, 0.076, 0.084);
const vec3 SCUM = vec3(0.14, 0.15, 0.14);  // a pale, greyed film
const float SHORE_B_M = 32.0;  // COLOR.b = metres to land / this (SphereWater.SHORE_B_M)

varying vec3 wpos;
varying vec2 rim;  // x: 0 in the middle of the hex .. 1 on its rim, y: x times the clarity at the rim there

void vertex() {
	int at = int(round(COLOR.a * 16.0)) - 1;
	rim = vec2(0.0);
	if (at >= 0 && at < 12) {
		vec4 four = at < 4 ? rim_a : (at < 8 ? rim_b : rim_c);
		rim = vec2(1.0, four[at % 4]);
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.11, 0.17, 0.13));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// [water] Ocean swell: 24 m and 15 m, slowed to periods of about 8 and 6 s (k, k x speed).
const vec3 SWD0 = vec3(0.62, -0.2, 0.76);
const vec3 SWD1 = vec3(0.12, 0.66, -0.74);
const float SWK0 = 0.261799;
const float SWK1 = 0.418879;
const float SWW0 = 0.785398;
const float SWW1 = 1.047198;

// Gradient of the wave height field (world space). calm: 0 crisp .. 1 sluggish (polluted).
// fine: 1 near the camera, 0 where the three shortest waves are dropped. s: 0 lake .. 1 ocean.
vec3 wave_grad(vec3 p, float t, float calm, float fine, float s, float pixel_m, out float lost) {
	// Keep the lookup tables local. GLES retains global array names on each shader compile.
	// direction (any 3D: its part along the ground sets the heading), wavelength m, slope
	const vec3 WD[7] = vec3[](vec3(0.71, 0.12, 0.69), vec3(-0.35, 0.62, 0.70), vec3(0.88, -0.45, 0.15),
		vec3(-0.6, -0.5, 0.62), vec3(0.2, 0.93, -0.3), vec3(0.55, 0.4, -0.73), vec3(-0.82, 0.21, -0.53));
	// Wavelengths 9.0, 5.7, 3.4, 2.1, 1.3, 0.83, 0.53 m: k = 2 pi / L, speed = sqrt(9.8 / k).
	const float WK[7] = float[](0.698132, 1.102313, 1.847996, 2.991993, 4.833219, 7.570103, 11.855067);
	const float WSP[7] = float[](3.746661, 2.981677, 2.302834, 1.809809, 1.423950, 1.137790, 0.909203);
	const float WS[7] = float[](0.05, 0.05, 0.045, 0.04, 0.035, 0.028, 0.02);
	vec3 g = vec3(0.0);
	lost = 0.0;
	// [soft-edges] One pace for all water. It hung on the clarity, so two hexes never met wave to wave,
	// and wherever the clarity changes the waves raced (the pace is multiplied by the whole TIME).
	const float slow = 0.8;  // sphere_ground.gdshader's far water keeps the same
	for (int i = 0; i < 4; i++) {
		float ph = dot(p, WD[i]) * WK[i] - t * WSP[i] * slow * WK[i] + float(i) * 1.7;
		float a = WS[i] * mix(1.0, i < 3 ? 0.86 : 0.55, calm);  // polluted water: the small ripples die
		a *= i < 2 ? mix(0.65, 1.0, s) : 1.0;  // [water] lakes: a short fetch, smaller long waves
		// Match the far shell's wave filtering and reflected horizon.
		float keep = 1.0 - smoothstep(0.5, 1.3, pixel_m * WK[i]);
		lost += a * a * (1.0 - keep * keep);
		g += WD[i] * a * keep * cos(ph);
	}
	if (fine > 0.0) {
		for (int i = 4; i < 7; i++) {
			float ph = dot(p, WD[i]) * WK[i] - t * WSP[i] * slow * WK[i] + float(i) * 1.7;
			float a = WS[i] * mix(1.0, 0.54, calm) * fine;
			g += WD[i] * a * cos(ph);
		}
	}
	if (s > 0.01) {  // [water] the ocean's long swell under the wind waves
		float sa = s * mix(1.0, 0.5, calm);
		g += SWD0 * (0.075 * sa) * cos(dot(p, SWD0) * SWK0 - t * SWW0 * slow);
		g += SWD1 * (0.055 * sa) * cos(dot(p, SWD1) * SWK1 - t * SWW1 * slow + 2.3);
	}
	return g;
}

#ifdef GF_BANK_REFLECTIONS
uniform sampler2D reflection_view : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D reflection_depth : hint_depth_texture, repeat_disable, filter_nearest;

// March in view space. A hit requires a foreground depth crossing on the
// upper side of the water. Samples off screen fall back to sky reflection.
vec4 bank_mirror(vec3 origin, vec3 dir, mat4 proj, mat4 invproj) {
	vec4 start = proj * vec4(origin, 1.0);
	vec4 step_v = proj * vec4(dir, 0.0);
	float low = 0.0;
	// The Wend is wider than the old 44 m cutoff. Cover the other bank
	// in the same 15 samples, keeping the small first step near the lens.
	float high = 0.36 + min(0.58, -origin.z * 0.025);
	vec2 q = vec2(0.);
	float error_z = 0.;
	int hit = 0; // First crossing, then three refinements within the same sample budget.
	for (int i = 0; i < 15; i++) {
		float dist = hit == 0 ? high : mix(low, high, 0.5);
		vec4 sample_p = start + step_v * dist;
		if (sample_p.w < 0.01) { break; }
		vec2 uv = sample_p.xy * (0.5 / sample_p.w) + vec2(0.5);
		if (max(abs(uv.x - 0.5), abs(uv.y - 0.5)) >= 0.499) { break; }
		float ndc = textureLod(reflection_depth, uv, 0.).r;
		ndc = mix(CLIP_SPACE_FAR, 1., ndc);
		float z = (invproj[2].z * ndc + invproj[3].z) / (invproj[2].w * ndc + invproj[3].w);
		float dz = z - (origin.z + dir.z * dist);
		if (dz > 0.0) {
			high = dist;
			q = uv;
			error_z = dz;
			if (hit == 0) { hit = 1; }
		} else {
			low = dist;
			if (hit == 0) {
				if (high >= 100.0) { break; }
				high = min(high * 1.54 + 0.15, 100.0);
			}
		}
		if (hit != 0) {
			if (hit >= 4) { break; }
			hit += 1;
		}
	}
	if (hit == 0) { return vec4(0.); }
	float alpha = (1. - smoothstep(0.27, 0.78 + 0.086 * high, error_z))
		* (1. - smoothstep(0.41, 0.50, max(abs(q.x - 0.5), abs(q.y - 0.5))))
		* (1. - smoothstep(56., 100., high));
	return vec4(textureLod(reflection_view, q, 0.).rgb, alpha);
}
#endif

void fragment() {
	// The hex's own clarity in its middle, easing into its neighbours' toward the rim.
	float c = clamp(mix(clarity, rim.y / max(rim.x, 0.001), smoothstep(0.3, 1.0, rim.x)), 0.0, 1.0);
	float s = clamp(sea, 0.0, 1.0);
	float shore = COLOR.r;
	float deep = COLOR.g;
	float land_m = COLOR.b * SHORE_B_M;
	vec3 up = normalize(wpos);
	float cam_d = length(CAMERA_POSITION_WORLD - wpos);
	// At the low play camera, a pixel looking along the water can span
	// metres before the distance cut-off. Filter the ripples by their
	// projected wavelength so small ones cannot flash across the horizon.
	float pixel_m = max(length(dFdx(wpos)), length(dFdy(wpos)));
	float fine = 1.0 - smoothstep(ripple_far * 0.6, ripple_far, cam_d);
	fine *= 1.0 - smoothstep(0.06, 0.25, pixel_m);
	float lost;
	vec3 g = wave_grad(wpos, TIME, 1.0 - c, fine, s, pixel_m, lost);
	float slope = sqrt(lost * 0.5);
	// Irregular chop on top (value noise, finite differences along the ground): the sines alone
	// lined the sun's glitter up in stripes.
	vec3 tx = normalize(cross(up, vec3(0.0, 0.0, 1.0) + up.yzx * 0.1));
	vec3 tz = cross(tx, up);
	// Small wind ripples move under the broad swell. Resolve them in
	// metres per pixel across the view, including glancing angles.
	float footprint = sqrt(max(1e-9, length(cross(dFdx(wpos), dFdy(wpos)))));
	float capillary = (1.0 - smoothstep(0.08, 0.34, footprint)) * (1.0 - smoothstep(58., 100., cam_d));
	float ripple = 0.0;
	if (capillary > 0.0) {
		vec3 q = wpos * vec3(1.23, 0.96, 1.74) + vec3(TIME * 0.31, TIME * 0.14, -TIME * 0.19);
		float broad = vnoise(q) - 0.5;
		// Cross the two wind directions to break up parallel wave trains.
		vec3 little_waves = wpos * vec3(4.86, 3.2, 6.34) + broad * vec3(1.4, 0.7, 1.0);
		float chop = vnoise(little_waves - vec3(0.52, 0.33, 0.46) * TIME) - 0.5;
		float detail = vnoise(little_waves * 2.14 + vec3(0.52, 0.31, 0.17) * TIME) - 0.5;
		float visible = 1.0 - smoothstep(0.023, 0.084, footprint);
		ripple = (chop + visible * detail * 0.45) * capillary * mix(0.34, 0.93, 1.0 - smoothstep(0.04, 0.18, footprint));
		g += (tx * (broad + 0.82 * ripple) + tz * (1.33 * ripple - 0.51 * broad)) * mix(0.16, 0.20, c) * capillary;
	}
	g -= up * dot(g, up);
	g *= mix(0.68, 0.94, s);
	vec3 nw = normalize(up - g);
	vec3 dx = dFdx(nw);
	vec3 dy = dFdy(nw);
	float variance = 0.36 * (dot(dx, dx) + dot(dy, dy)) + 0.5 * lost;
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	vec3 vw = normalize(CAMERA_POSITION_WORLD - wpos);
	float ndv = clamp(dot(nw, vw) + 0.36 * slope, 0.0, 1.0);
	// [first-hour] A little more mirror from the high play camera (it was 2% and the fifth power: the
	// water showed only its body colour unless seen almost flat).
	float fres = min(1.0, 0.16 + 0.14 * sky_low + 0.83 * pow(1.0 - ndv, 2.8));

	// [water] Waves lapping in. dist: metres to land, bent by a slow noise so the crests wander
	// instead of copying the hex shoreline. ph grows outward and with time, so a crest (fixed ph)
	// walks shoreward; each crest (floor of ph) keeps its own strength and its own breaks.
	float lap = 0.0;  // the crest's face: mirrors a little more sky
	float trough = 0.0;  // the back slope behind it: a touch darker, so the line reads softly
	float lap_foam = 0.0;  // the thin edge where it breaks
	float swash = 0.0;  // wet sheen as each wave runs up the bank
	float lap_far = 1.0 - smoothstep(ripple_far * 0.9, ripple_far * 1.5, cam_d);
	lap_far *= 1.0 - smoothstep(0.11, 0.62, pixel_m);
	float reach = mix(5.5, 15.0, s);
	if (lap_far > 0.0 && land_m < reach + 2.0) {
		float spacing = mix(2.4, 6.0, s);
		float period = mix(5.0, 7.5, s);
		float wob = vnoise(wpos * mix(0.2, 0.09, s) + vec3(0.0, TIME * 0.015, 0.0));
		float dist = land_m + (wob - 0.5) * mix(1.8, 4.0, s);
		float ph = dist / spacing + TIME / period;
		float n = floor(ph);
		float w = ph - n;  // 0 at a crest's steep shore-side front, rising behind it
		float r = hash3(vec3(n * 1.37, 4.1, n * 0.71));
		float seg = vnoise(wpos * mix(0.42, 0.2, s) + vec3(r * 31.0, n * 5.3, TIME * 0.02));
		float brk = smoothstep(0.28, 0.62, seg) * mix(0.4, 1.0, r);
		float crest = smoothstep(0.0, 0.07, w) * (1.0 - smoothstep(0.07, 0.5, w));
		float edge = smoothstep(0.0, 0.025, w) * (1.0 - smoothstep(0.025, 0.08, w));
		float grow = 1.0 - smoothstep(reach * 0.4, reach, dist);  // rise out of the open water
		float amp = mix(0.3, 1.0, c) * lap_far;  // stagnant water barely stirs
		lap = crest * brk * grow * amp;
		trough = smoothstep(0.4, 0.62, w) * (1.0 - smoothstep(0.62, 0.95, w)) * brk * grow * amp;
		// The foam edge only in the last few metres, where the crest steepens and breaks.
		float fbits = smoothstep(0.3, 0.7, vnoise(wpos * 2.1 + vec3(n * 3.1, 0.0, TIME * 0.05)));
		lap_foam = edge * brk * (1.0 - smoothstep(1.2, mix(3.2, 6.0, s), dist)) * mix(0.5, 1.0, fbits) * amp;
		// Swash: the band at the bank glistens as a wave arrives, then dulls until the next.
		swash = (1.0 - smoothstep(0.8, mix(2.6, 3.8, s), dist)) * (0.3 + 0.7 * exp(-w * 3.0)) * amp;
	}

	// Body: shallow -> deep, murky -> clear; the ocean bluer and deeper than a lake.
	vec3 cl_sh = mix(CLEAR_SHALLOW, SEA_SHALLOW, s);
	vec3 cl_dp = mix(CLEAR_DEEP, SEA_DEEP, s);
	// Clean shallows: the light bed shows through near the bank, turquoise a few metres out and
	// sandy right at the edge (a milky mix of the two read as murk).
	float bed = (1.0 - smoothstep(0.8, mix(5.0, 9.0, s), land_m)) * c;
	cl_sh = mix(cl_sh, AQUA, bed * 0.6);
	cl_sh = mix(cl_sh, SAND_BED, (1.0 - smoothstep(0.6, 2.4, land_m)) * c * 0.3);
	vec3 shallow = mix(MURKY_SHALLOW, cl_sh, c);
	vec3 deep_c = mix(MURKY_DEEP, cl_dp, c);
	vec3 col = mix(shallow, deep_c, smoothstep(0.0, 1.0, deep));
	col += vec3(0.045, 0.065, 0.065) * lap * c;  // the thin crest lets more light through
	// Polluted: drifting blotches of yellowed scum and an oily film.
	float scum = 0.0;
	float oil = 0.0;
	if (c < 0.999) {
		float sn = vnoise(wpos * 0.55 + vec3(TIME * 0.025, 0.0, TIME * 0.018));
		if (fine > 0.0) {
			sn += (vnoise(wpos * 1.9 - vec3(0.0, TIME * 0.04, 0.0)) - 0.5) * 0.25 * fine;
		}
		// [light] at most 35% opaque; about 15% of dirty water, 5% of half-clean, none when clean; near the bank
		scum = smoothstep(0.66, 0.84, sn) * (1.0 - c) * (1.0 - c) * (1.0 - smoothstep(0.25, 0.8, deep));
		col = mix(col, SCUM, scum * 0.35);
		if (lap_far > 0.0) {
			oil = smoothstep(0.35, 0.7, vnoise(wpos * 0.21 + vec3(-TIME * 0.012, TIME * 0.01, 0.0))) * (1.0 - scum) * (1.0 - c) * lap_far;
		}
	}
	// Foam along the waterline: a soft band that breathes with the waves (and runs up with the swash).
	float fn = vnoise(wpos * 1.7 + vec3(0.0, TIME * 0.25, 0.0));
	float foam = smoothstep(0.62, 0.95, shore + (fn - 0.5) * 0.35 + 0.06 * sin(TIME * 1.3 + dot(wpos, vec3(0.4, 0.3, 0.5))) + swash * 0.05);
	foam = max(foam * mix(0.32, 0.59, c), lap_foam * 0.65);
	vec3 foam_c = mix(vec3(0.31, 0.34, 0.33), vec3(0.8, 0.86, 0.85), c);  // [water] dirty foam is dim and grey-green
	ALBEDO = mix(col, foam_c, foam);
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	SPECULAR = 0.0;

	// The sky in the water (our own, so every renderer shows the same): zenith overhead, the
	// horizon colour at grazing angles, dimmed by night; murky water mirrors less.
	vec3 rv = reflect(-vw, nw);
	float el = clamp(dot(rv, up) + 2.0 * slope, 0.0, 1.0);
	vec3 sky = mix(sky_hor, sky_zen, mix(0.3, 0.05, sky_low) + mix(0.7, 0.95, sky_low) * smoothstep(0.0, mix(0.45, 0.85, sky_low), el));  // [first-hour] low sun: the warm band reaches higher in the mirror (the shaded water was near black); blue-leaning by day: the dusty horizon alone read as concrete
	// [water] A film on stagnant water: the sky it mirrors is greyed and yellowed, not blue.
	vec3 dull = vec3(dot(sky, vec3(0.3, 0.5, 0.2))) * vec3(0.9, 0.96, 1.0);
	sky = mix(mix(mix(sky, sky_zen, 0.35 * (1.0 - sky_low)), dull, 0.4), sky, c);
	// [first-hour] Golden hour: the water toward a low sun mirrors its warm glow (the reference's
	// wide gold on the flood), dirty water too: a film still shines at a grazing angle.
	vec3 rvh = rv - up * dot(rv, up);
	vec3 sdh = sun_dir - up * dot(sun_dir, up);
	float toward = pow(max(dot(normalize(rvh + vec3(1e-5)), normalize(sdh + vec3(1e-5))), 0.0), 3.0) * sky_low * sun_vis;
	// Wind catches the film in narrow facets. Carry the same sky tint
	// and moving highlights across the near and distant water.
	float facet = smoothstep(-0.11, 0.12, dot(g, vw) * 0.60 + ripple * 0.33);
	sky = mix(sky, vec3(dot(sky, vec3(0.27, 0.53, 0.2))) * vec3(0.76, 1.02, 1.13), 0.68 * (1.0 - c));
	sky = mix(sky, sun_col * vec3(1.0, 0.88, 0.72), toward * 0.62);
	sky *= mix(0.69, 1.42, facet);
	// Light from the lower sky still catches the surface in shadow.
	if (OUTPUT_IS_SRGB) {
		sky = mix(sky, sqrt(max(sky, vec3(0.0))), 0.52);
	}

	// [water] Thin-film oil: the mirrored sky shifts through faint rainbow bands at grazing angles.
	// From the flat surface and broad noise only (the rippled normal made it a pixel speckle).
	if (oil > 0.001) {
		float gz = 1.0 - clamp(dot(up, vw), 0.0, 1.0);
		float hue = vnoise(wpos * 0.32 + vec3(TIME * 0.02, 0.0, 0.0)) * 1.3 + gz * 0.7;
		// [light] A dull two-tone sheen (straw to steel blue), not the full rainbow: at dusk its violet
		// and green bands were the strongest colour on the lake (the art direction: no violet in the world).
		vec3 film = mix(vec3(1.06, 0.99, 0.84), vec3(0.82, 0.93, 1.05), 0.5 + 0.5 * cos(6.2832 * hue));
		sky *= mix(vec3(1.0), film, oil * smoothstep(0.4, 0.92, gz) * 0.5);
	}
	// [water] Murky water mirrors a dull sky (a film on it, no crisp surface), the ocean a wide one;
	// scum is matte. A crest's face and the swash take a little more sky.
	float mirror = mix(0.78, mix(0.82, 0.89, s), c) * (1.0 - scum * 0.6);
	float sheen = (1.0 + lap * 0.9 + swash * 0.35 * mix(0.4, 1.0, c)) * (1.0 - trough * 0.15);
	// [art1] sky_zen / sky_hor already are the night colours at night; the old extra 0.25 left the
	// night lake black. Calm night water mirrors more of the low sky than the capped day value.
	vec3 em = sky * min(fres * sheen, mix(0.9, mix(0.8, 0.88, sky_low), sky_day)) * mirror * (1.0 - foam * 0.8) * mix(1.5, 1.0, sky_day);
	// Sun glints on the wave facets (and a broad sheen), only with the sun up; the film softens the peak.
	vec3 h = normalize(sun_dir + vw);
	float nh = clamp(dot(nw, h), 0.0, 1.0);
	// Broaden a highlight across unresolved normals, reducing peak energy
	// in proportion. The same wave shouldn't flash white, vanish, repeat.
	float gloss = mix(185.0, 550.0, c);
	float visibility = 1.0 / (1.0 + variance * gloss);
	float glint = pow(nh, gloss * visibility) * visibility * mix(0.65, 4.0, c * c) + pow(nh, 60.0) * mix(0.08, 0.12, c);
	float lit = glint * sun_vis * (1.0 - foam) * (1.0 - scum);
	// [first-hour] The low sun's glitter path: broad and soft, calm (no sparkle), on any water.
	lit += pow(nh, 26.0) * 0.55 * sky_low * sun_vis * (1.0 - foam) * (1.0 - scum * 0.5) * mix(0.75, 1.0, c);
	// Both at once on murky water burned a white hole beside Tidewell's landing. The part over a
	// half is held down there; clean water keeps nearly all of its sparkle.
	float over = max(lit - 0.5, 0.0);
	em += sun_col * (min(lit, 0.5) + over / (1.0 + over * mix(3.0, 0.2, c)));
	em += mix(sky_hor, sky_zen, 0.5) * 0.3 * (1.0 - sky_day) * (1.0 - foam);  // [art1] skylight scattered in the water: no black holes at night
	if (moon_vis > 0.001) {
		float nm = clamp(dot(nw, normalize(moon_dir + vw)), 0.0, 1.0);
		em += vec3(0.62, 0.72, 1.0) * (pow(nm, mix(90.0, 260.0, c) * visibility) * visibility * mix(0.35, 1.3, c) + pow(nm, 24.0) * 0.05) * moon_vis * (1.0 - foam);
	}
#ifdef GF_BANK_REFLECTIONS
	if (cam_d < 72.0 && dot(vw, up) > 0.01) {
		// Wind distorts the image. A water pixel viewed from farther
		// away covers many wavelets, so keep the silhouette together.
		float distortion = mix(0.48, 0.19, smoothstep(9.0, 38.0, cam_d));
		vec3 mirrored = reflect(-vw, normalize(up - distortion * g));
		vec3 view_ray = (VIEW_MATRIX * vec4(mirrored, 0.)).xyz;
		vec4 bank = bank_mirror(VERTEX, view_ray, PROJECTION_MATRIX, INV_PROJECTION_MATRIX);
		float weight = bank.a * (1.0 - smoothstep(42., 72., cam_d)) * (1.0 - foam);
		// The light from the other bank replaces some of the diffuse
		// water as well as the sky. Straight addition washes out shadows.
		float reflected = weight * 0.90 * smoothstep(0.01, 0.04, dot(vw, up));
		ALBEDO *= 1.0 - reflected * 0.80;
		em = mix(em, bank.rgb * (0.2 + fres * 0.70) * (0.9 + ripple * 0.42), reflected);
	}
#endif
	EMISSION = em;

	// See-through over the shallows once it is clean; murky water stays nearly opaque.
	float a_sh = mix(0.88, 0.4, c);
	float a_dp = mix(0.97, mix(0.93, 0.96, s), c);  // [water] deep clean water: its own colour, not the mud bed
	ALPHA = clamp(mix(a_sh, a_dp, smoothstep(0.0, 0.7, deep)) + fres * 0.25 + foam * 0.4 + lap * 0.08, 0.0, 1.0);
	if (ice > 0.0) {
		float drifted = smoothstep(0.42, 0.7, vnoise(wpos * 0.045) * 0.7 + vnoise(wpos * 0.21) * 0.3);
		float crack = 1.0 - smoothstep(0.0, 0.02, abs(vnoise(wpos * 0.16 + 7.0) - 0.5));
		vec3 sheet = mix(vec3(0.42, 0.62, 0.78), vec3(0.16, 0.36, 0.56), deep * mix(0.5, 1.0, c));
		sheet = mix(sheet, vec3(0.75, 0.86, 0.94), crack * 0.5);
		ALBEDO = mix(ALBEDO, mix(sheet, vec3(0.8, 0.87, 0.94), drifted * 0.8), ice);
		EMISSION *= 1.0 - 0.75 * ice;
		ALPHA = mix(ALPHA, 1.0, ice);
	}
}
