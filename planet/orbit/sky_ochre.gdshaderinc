// [sky] Ochre's own sky features on the globe, called from planet_extras (sky_planets.gdshaderinc).
// Its uniforms all start ochre_ and are set from data/globe_skies/ochre.json "shader"; at their
// defaults the feature is off and costs one branch.

// The desert world: heat shimmer, blown dust veils.
uniform float ochre_on = 0.0;

vec3 ochre_extras(vec3 col, vec3 d, float e, float c1, float s1e, inout float occl, bool cube) {
	if (ochre_on < 0.5) {
		return col;
	}
	return col;
}
