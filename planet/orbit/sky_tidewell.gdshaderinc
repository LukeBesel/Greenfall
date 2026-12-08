// [sky] Tidewell's own sky features on the globe, called from planet_extras (sky_planets.gdshaderinc).
// Its uniforms all start tide_ and are set from data/globe_skies/tidewell.json "shader"; at their
// defaults the feature is off and costs one branch.

// The water world: sea mist on the horizon, sun glitter haze, rainbows after showers.
uniform float tide_on = 0.0;

vec3 tide_extras(vec3 col, vec3 d, float e, float c1, float s1e, inout float occl, bool cube) {
	if (tide_on < 0.5) {
		return col;
	}
	return col;
}
