// [sky] Tidewell's own sky features on the globe, called from planet_extras (sky_planets.gdshaderinc).
// Its uniforms all start tide_ and are set from data/globe_skies/tidewell.json "shader"; at their
// defaults the feature is off and costs one branch.
//
// The water world. Dirty: a milky, grey-green sky over a sea mist that hugs the horizon, soft light.
// Healed: a luminous aqua dome, the mist thinned to a pale band, pastel pink-lavender sunsets, teal
// nights. After a shower on a healed planet, with the sun low behind you, a faint rainbow stands on
// the far side (the 42 degree bow round the point opposite the sun). All of it is a grade over the
// shared sky (a tint keeps the suns' brightness), so the sky keeps its own gradients.

uniform float tide_on = 0.0;
uniform vec3 tide_tint = vec3(1.0);          // day dome multiplier (the "_clean" value eases in with clarity)
uniform float tide_milk = 0.0;               // humid haze: how much the day dome goes milky (grey-green)
uniform vec3 tide_milk_col : source_color = vec3(0.74, 0.8, 0.78);
uniform vec3 tide_mist : source_color = vec3(0.7, 0.78, 0.76);  // sea mist colour by day
uniform float tide_mist_amt = 0.0;           // mist band strength at the horizon
uniform float tide_mist_h = 0.12;            // how high the mist band climbs (sin of elevation)
uniform vec3 tide_dusk_tint = vec3(1.0);     // low-sun sky multiplier (pink-lavender)
uniform vec3 tide_night_tint = vec3(1.0);    // night dome multiplier (teal)
uniform float tide_bow = 0.0;                // rainbow strength (0 off)
uniform float tide_wet = 0.0;                // the air still wet after a shower (the rain_mist spell): the bow without a thick deck
uniform vec3 tide_aqua : source_color = vec3(0.3, 0.66, 0.86);  // the healed sky's luminous aqua
uniform float tide_aqua_amt = 0.0;           // how far the day dome leans to it (eases in with clarity)

vec3 tide_hue(float x) {
	// x 0 (inner, violet) .. 1 (outer, red): a soft spectrum, warm side a little wider (as seen).
	vec3 c = mix(vec3(0.42, 0.28, 0.85), vec3(0.25, 0.48, 1.0), smoothstep(0.0, 0.2, x));
	c = mix(c, vec3(0.3, 0.85, 0.45), smoothstep(0.18, 0.4, x));
	c = mix(c, vec3(1.0, 0.9, 0.32), smoothstep(0.4, 0.58, x));
	c = mix(c, vec3(1.0, 0.55, 0.2), smoothstep(0.58, 0.78, x));
	return mix(c, vec3(1.0, 0.22, 0.16), smoothstep(0.78, 0.97, x));
}

vec3 tide_extras(vec3 col, vec3 d, float e, float c1, float s1e, inout float occl, bool cube) {
	if (tide_on < 0.5) {
		return col;
	}
	float h = clamp(e, 0.0, 1.0);
	float low = (1.0 - smoothstep(0.0, 0.32, s1e)) * smoothstep(-0.22, 0.0, s1e);  // golden hour .. blue hour
	float noon = day * (1.0 - low);
	// The suns keep their brightness: the grade fades out right round the primary.
	float near_sun = smoothstep(0.995, 0.99985, c1);
	// Humid air: a milky, grey-green dome (less as the planet heals; tide_milk eases with clarity).
	float lum = dot(col, vec3(0.3, 0.55, 0.15));
	col = mix(col, tide_milk_col * lum * 1.18, tide_milk * noon * (1.0 - near_sun) * mix(0.6, 1.0, 1.0 - h));
	// The day dome's own hue (aqua on a healed planet).
	col *= mix(vec3(1.0), tide_tint, noon * (1.0 - near_sun));
	// A healed sea sky: luminous aqua through the middle of the dome, the zenith keeping its depth.
	float mid = smoothstep(0.0, 0.12, h) * (1.0 - 0.45 * smoothstep(0.35, 0.95, h));
	col = mix(col, tide_aqua * mix(0.92, 1.0, 1.0 - h), tide_aqua_amt * mid * noon * (1.0 - near_sun));
	// Low sun: the sea air turns the sunset pastel, rose and lavender above a softer rim.
	col *= mix(vec3(1.0), tide_dusk_tint, low * smoothstep(0.0, 0.25, h + 0.04) * (1.0 - near_sun));
	// Night: a teal dome, not Verdance's navy.
	col *= mix(vec3(1.0), tide_night_tint, (1.0 - day) * (1.0 - low * 0.5));
	// Sea mist hugging the horizon, lit warm toward a low sun, dark teal at night.
	float band = 1.0 - smoothstep(0.0, tide_mist_h, h);
	vec3 mist = tide_mist * mix(0.3, 1.0, max(day, low * 0.6)) * mix(vec3(0.42, 0.62, 0.66), vec3(1.0), max(day, low * 0.6));  // (at night a dim teal, as bright as the horizon: no dark stripe)
	mist += sun1_color * vec3(1.0, 0.78, 0.6) * pow(max(c1, 0.0), 6.0) * 0.35 * max(low, 0.25) * smoothstep(-0.1, 0.02, s1e);
	col = mix(col, mist, band * band * tide_mist_amt * (1.0 - 0.75 * near_sun));
	return col;
}

// The rainbow: after rain (a wet, cloudy sky, or the steam that follows a shower), with the sun low
// and behind the viewer. Drawn over the clouds: the falling drops stand in front of the deck.
vec3 tide_rainbow(vec3 col, vec3 d, float e, float s1e) {
	if (tide_on < 0.5 || tide_bow <= 0.0 || e <= 0.0) {
		return col;
	}
	float wet = max(smoothstep(0.52, 0.72, clouds), tide_wet) * (1.0 - rain * 0.6);
	float sun_ok = smoothstep(-0.01, 0.06, s1e) * (1.0 - smoothstep(0.42, 0.62, s1e));
	float k = tide_bow * wet * sun_ok * day;
	if (k <= 0.001) {
		return col;
	}
	float ang = acos(clamp(dot(d, -sun1_dir), -1.0, 1.0));
	float x = (ang - 0.7) / 0.042;  // 40.1 .. 42.5 degrees: violet inside, red outside
	float w = smoothstep(-0.05, 0.2, x) * (1.0 - smoothstep(0.85, 1.05, x));
	// Brighter sky inside the bow, a touch darker just outside it (Alexander's band).
	float inside = (1.0 - smoothstep(0.62, 0.71, ang)) * 0.05;
	float fade = smoothstep(0.0, 0.05, e) * (1.0 - smoothstep(0.35, 0.7, e)) * k;
	float lum = max(dot(col, vec3(0.3, 0.55, 0.15)), 0.2);
	vec3 hue = tide_hue(clamp(x, 0.0, 1.0));
	// (Light alone turned the red side white on a blue sky: some of the sky gives way to the colour.)
	col = mix(col, hue * lum * 1.35, w * fade * 0.27);
	return col + (hue * w * 0.3 + vec3(inside)) * lum * fade;
}
