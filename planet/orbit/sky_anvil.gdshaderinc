// [sky] Anvil's own sky features on the globe, called from planet_extras (sky_planets.gdshaderinc).
// Its uniforms all start anvil_ and are set from data/globe_skies/anvil.json "shader"; at their
// defaults the feature is off and costs one branch.

// The foundry world: smog glow on the horizon at night, ember haze.
uniform float anvil_on = 0.0;

vec3 anvil_extras(vec3 col, vec3 d, float e, float c1, float s1e, inout float occl, bool cube) {
	if (anvil_on < 0.5) {
		return col;
	}
	return col;
}
