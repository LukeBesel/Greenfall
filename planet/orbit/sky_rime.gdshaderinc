// [sky] Rime's own sky features on the globe, called from planet_extras (sky_planets.gdshaderinc).
// Its uniforms all start rime_ and are set from data/globe_skies/rime.json "shader"; at their
// defaults the feature is off and costs one branch.

// Gas giant (Vane, ringed), aurora curtains, the ice-crystal halo round the suns.
uniform float rime_on = 0.0;

vec3 rime_extras(vec3 col, vec3 d, float e, float c1, float s1e, inout float occl, bool cube) {
	if (rime_on < 0.5) {
		return col;
	}
	return col;
}
