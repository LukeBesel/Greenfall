// [sky] Anvil's own sky features on the globe, called from planet_extras (sky_planets.gdshaderinc).
// Its uniforms all start anvil_ and are set from data/globe_skies/anvil.json "shader"; at their
// defaults the feature is off and costs one branch.
//
// The foundry world. While it is dirty a smog lid hangs over it: brown-amber overhead, a
// sulphur-orange band at the horizon with slow darker streaks of smoke in it, the suns a dim copper
// disc, the stars hidden; at night the furnaces light the smog from below, an orange-red glow
// along the horizon under a murky dome. As the planet is cleaned (clarity) the lid lifts: a cool
// steel-blue sky with a violet cast overhead, stars, and only a faint warm glow left at night.

uniform float anvil_on = 0.0;
uniform float anvil_smog = 1.0;          // how thick the lid is on a dirty planet (0..1)
uniform vec3 anvil_smog_top : source_color = vec3(0.34, 0.25, 0.18);   // overhead, by day
uniform vec3 anvil_smog_low : source_color = vec3(0.86, 0.56, 0.28);   // the sulphur band at the horizon
uniform vec3 anvil_smog_dusk : source_color = vec3(0.78, 0.26, 0.1);   // the lid with the sun low: rust red
uniform vec3 anvil_smog_night : source_color = vec3(0.055, 0.035, 0.028);  // the murky dome at night
uniform vec3 anvil_copper : source_color = vec3(1.0, 0.56, 0.26);      // the sun seen through smog
uniform float anvil_streaks = 0.35;      // smoke streaks low on the horizon by day
uniform float anvil_glow = 1.0;          // the foundry glow on the night horizon
uniform vec3 anvil_glow_col : source_color = vec3(1.0, 0.36, 0.12);
uniform float anvil_glow_clean = 0.12;   // what is left of it on a healed planet (share of the dirty glow)
uniform vec3 anvil_clean_tint : source_color = vec3(0.9, 0.95, 1.12);  // healed: steel-violet overhead
uniform float anvil_clean_amt = 0.6;
uniform vec3 anvil_red_sunset : source_color = vec3(1.08, 0.7, 0.58);  // healed sunsets: deeper red

vec3 anvil_extras(vec3 col, vec3 d, float e, float c1, float s1e, inout float occl, bool cube) {
	if (anvil_on < 0.5) {
		return col;
	}
	float h = clamp(e, 0.0, 1.0);
	// How much smog: it follows the whole planet's clean-up (clarity) and the near air (haze).
	// (Slowly, all the way to a healed planet: the lid is Anvil's measure of progress, not the first hexes'.)
	float smog = anvil_smog * (1.0 - smoothstep(0.05, 1.0, clarity)) * mix(0.8, 1.0, haze);
	// A local frame round the up direction, for the azimuth (streaks, glow patches).
	vec3 t1 = normalize(abs(up_dir.y) < 0.95 ? cross(up_dir, vec3(0.0, 1.0, 0.0)) : cross(up_dir, vec3(1.0, 0.0, 0.0)));
	vec3 t2 = cross(up_dir, t1);
	float az = atan(dot(d, t2), dot(d, t1));
	vec2 azv = vec2(cos(az), sin(az));
	// Toward the sun round the horizon (1) or away from it (0).
	vec3 dh = d - up_dir * e;
	vec3 sh = sun1_dir - up_dir * s1e;
	float toward = dot(dh, sh) / max(length(dh) * length(sh), 1e-4) * 0.5 + 0.5;
	// The suns' light on the lid: the sun side keeps it a little after sunset.
	float lit = smoothstep(-0.14, 0.12, s1e + 0.06 * toward * toward);
	float low = 1.0 - smoothstep(0.02, 0.38, s1e);  // golden hour on Anvil: the lid goes rust red

	// By day: the lid. Its own gradient (bright sulphur band low, brown overhead), deep rust red
	// toward a low sun and dark brown away from it, the suns' light scattered into it round the sun.
	vec3 lid = mix(anvil_smog_low, anvil_smog_top, pow(h, 0.55));
	vec3 lid_low = anvil_smog_dusk * mix(0.3, 1.15, toward * toward) * mix(1.0, 0.5, pow(h, 0.7));
	lid = mix(lid, lid_low, low * 0.85);
	float a1 = 2.0 * asin(clamp(length(d - sun1_dir) * 0.5, 0.0, 1.0));
	lid += anvil_copper * (exp(-a1 / 0.35) * 0.22 + exp(-a1 / 0.1) * 0.25) * lit;
	if (!cube) {
		// Slow, faint smoke streaks: long bands low over the horizon, drifting with the wind.
		float band = 1.0 - smoothstep(0.02, 0.22, h);
		if (band > 0.0 && anvil_streaks > 0.0) {
			float n = vnoise(vec3(azv * 5.0 + vec2(cloud_t * 0.004, 0.0), h * 46.0));
			n = n * 0.7 + vnoise(vec3(azv * 13.0 - vec2(cloud_t * 0.006, 0.0), h * 90.0 + 3.0)) * 0.3;
			lid *= 1.0 - anvil_streaks * band * smoothstep(0.45, 0.8, n);
		}
	}
	// The lid only shows as much as there is light to see it by; at night it is a murky dome.
	vec3 lid_now = mix(anvil_smog_night, lid, lit);
	col = mix(col, lid_now, smog * mix(0.92, 0.82, smoothstep(0.0, 0.3, h)) * (1.0 - space));
	// The suns through the smog: a dim copper disc you can look at (the dome above hid the white one).
	if (!cube) {
		float disc = 1.0 - smoothstep(0.012, 0.019, a1);
		float vis1 = smoothstep(-0.02, 0.02, s1e);
		col += anvil_copper * (disc * 1.3 + exp(-a1 / 0.025) * 0.18) * smog * vis1;
	}
	// The stars stay hidden behind the lid (they come out as it lifts).
	occl = max(occl, smog * 0.9);

	// At night: the foundries light the smog from below along the horizon, in patches (the works
	// lie in different directions). What is left on a healed planet is a faint warm line.
	float night = 1.0 - smoothstep(-0.14, 0.04, s1e);
	float glow_amt = anvil_glow * mix(anvil_glow_clean, 1.0, smog / max(anvil_smog, 0.001)) * night;
	if (glow_amt > 0.0) {
		float patches = 0.55 + 0.45 * vnoise(vec3(azv * 2.6, 7.0));
		float g = exp(-max(e, 0.0) * mix(14.0, 7.0, smog)) * patches;
		g += exp(-max(e, 0.0) * 3.0) * 0.12 * smog;  // the lid itself lit a little, higher up
		col += anvil_glow_col * g * glow_amt * (cube ? 0.5 : 0.32);
	}

	// Healed: the clean sky takes a cool steel-violet cast overhead (Verdance's is a warmer blue),
	// and its sunsets burn deeper red than Verdance's gold (iron in the dust that is left).
	float healed = smoothstep(0.3, 1.0, clarity) * anvil_clean_amt;
	col = mix(col, col * anvil_clean_tint, healed * smoothstep(0.05, 0.6, h) * lit);
	float red = healed * low * lit * toward * toward * (1.0 - smoothstep(0.0, 0.45, h));
	col = mix(col, col * anvil_red_sunset, red);
	return col;
}
