shader_type spatial;
// Lake and ocean surface on the walkable globe. World-space waves meet across
// the water cells. COLOR.r is shore weight, g is depth and b is distance
// to land in units of SHORE_B_M. The distant terrain shares the reflection.
render_mode blend_mix, depth_draw_always, cull_back, diffuse_lambert, specular_disabled;

instance uniform float clarity = 0.0;
instance uniform float sea = 0.0;  // [water] 0 lake .. 1 ocean (SphereWater._sea_of)
#include "res://planet/sites/water_reflection.gdshaderinc"
// [v5load] Per-pixel cost. The three shortest waves (1.3 m and under) and the value-noise chop
// fade out between 0.6 x ripple_far and ripple_far from the camera, where they are a few pixels
// wide or less, and are not computed past it (SphereWater sets it by preset: Low 60 m, Medium
// 250 m, High 400 m). Wave numbers and speeds are constants now (they were a division and a
// square root per wave per pixel), and the scum noise is skipped on clean water.
// [water] The shore waves and the oil film follow the same limit (the swell is two more sines).
uniform float ripple_far = 250.0;

const vec3 AQUA = vec3(0.06, 0.23, 0.2);
const vec3 SAND_BED = vec3(0.3, 0.28, 0.19);
const float SHORE_B_M = 32.0;  // COLOR.b = metres to land / this (SphereWater.SHORE_B_M)

varying vec3 wpos;

void vertex() {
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

void fragment() {
	float c = clamp(clarity, 0.0, 1.0);
	float s = clamp(sea, 0.0, 1.0);
	float shore = COLOR.r;
	float deep = COLOR.g;
	float land_m = COLOR.b * SHORE_B_M;
	vec3 up = normalize(wpos);
	float cam_d = length(CAMERA_POSITION_WORLD - wpos);
	// At a low angle a single pixel can cover metres of water even nearby.
	float fp = max(length(dFdx(wpos)), length(dFdy(wpos)));
	float fine = (1.0 - smoothstep(ripple_far * 0.6, ripple_far, cam_d)) * (1.0 - smoothstep(0.05, 0.14, fp));
	float variance;
	vec3 g = water_slopes(wpos, TIME, 1.0 - c, fine, s, fp, 1.0, variance);
	// Irregular chop on top (value noise, finite differences along the ground): the sines alone
	// lined the sun's glitter up in stripes.
	vec3 tx = normalize(cross(up, vec3(0.0, 0.0, 1.0) + up.yzx * 0.1));
	vec3 tz = cross(tx, up);
	if (fine > 0.0) {
		vec3 q = wpos * mix(1.1, 0.8, s) + vec3(TIME * 0.21, TIME * 0.17, -TIME * 0.19);
		float n0 = vnoise(q);
		g += (tx * (vnoise(q + tx * 0.35) - n0) + tz * (vnoise(q + tz * 0.35) - n0)) * mix(0.08, 0.3, c) * fine;
	}
	g -= up * dot(g, up);
	vec3 nw = normalize(up - g);
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	vec3 vw = normalize(CAMERA_POSITION_WORLD - wpos);
	float ndv = clamp(dot(nw, vw) + 1.5 * sqrt(variance), 0.0, 1.0);
	float fres = 0.02 + 0.98 * pow(1.0 - ndv, 5.0);

	// [water] Waves lapping in. dist: metres to land, bent by a slow noise so the crests wander
	// instead of copying the hex shoreline. ph grows outward and with time, so a crest (fixed ph)
	// walks shoreward; each crest (floor of ph) keeps its own strength and its own breaks.
	float lap = 0.0;  // the crest's face: mirrors a little more sky
	float trough = 0.0;  // the back slope behind it: a touch darker, so the line reads softly
	float lap_foam = 0.0;  // the thin edge where it breaks
	float swash = 0.0;  // wet sheen as each wave runs up the bank
	float lap_far = 1.0 - smoothstep(ripple_far * 0.9, ripple_far * 1.5, cam_d);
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
		swash = (1.0 - smoothstep(0.8, mix(2.6, 3.8, s), dist)) * (0.3 + 0.7 * crest) * amp;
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
	// Polluted: matt scum and a faint oil sheen.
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
	foam = max(foam * mix(0.62, 0.6, c), lap_foam * 0.65);
	vec3 foam_c = mix(vec3(0.4, 0.41, 0.37), vec3(0.8, 0.86, 0.85), c);  // [water] dirty foam is grey
	ALBEDO = mix(col, foam_c, foam);
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	SPECULAR = 0.0;

	// The sky in the water (our own, so every renderer shows the same): zenith overhead, the
	// horizon colour at grazing angles, dimmed by night; murky water mirrors less.
	vec3 sky = water_sky(reflect(-vw, nw), up, sqrt(variance), c);
	// A faint straw and steel sheen on the broad oil patches.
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
	float mirror = mix(0.5, mix(0.72, 0.82, s), c) * (1.0 - scum * 0.6);
	float sheen = (1.0 + lap * 0.9 + swash * 0.35 * mix(0.4, 1.0, c)) * (1.0 - trough * 0.15);
	// [art1] sky_zen / sky_hor already are the night colours at night; the old extra 0.25 left the
	// night lake black. Calm night water mirrors more of the low sky than the capped day value.
	vec3 em = sky * min(fres * sheen, mix(0.9, mix(0.8, 0.88, sky_low), sky_day)) * mirror * (1.0 - foam * 0.8) * mix(1.5, 1.0, sky_day);
	em += water_highlights(nw, vw, c, variance) * (1.0 - foam) * (1.0 - scum);
	em += mix(sky_hor, sky_zen, 0.5) * 0.3 * (1.0 - sky_day) * (1.0 - foam);  // [art1] skylight scattered in the water: no black holes at night
	EMISSION = em;

	// See-through over the shallows once it is clean; murky water stays nearly opaque.
	float a_sh = mix(0.88, 0.4, c);
	float a_dp = mix(0.97, mix(0.93, 0.96, s), c);  // [water] deep clean water: its own colour, not the mud bed
	ALPHA = clamp(mix(a_sh, a_dp, smoothstep(0.0, 0.7, deep)) + fres * 0.25 + foam * 0.4 + lap * 0.08, 0.0, 1.0);
}
