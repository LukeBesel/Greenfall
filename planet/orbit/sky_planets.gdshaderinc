// [sky] Per-planet sky features for planet/orbit/orbit_sky.gdshader. One file per planet, each
// owning its own uniforms (prefixed, off by default) and set from data/globe_skies/<id>.json.

#include "res://planet/orbit/sky_rime.gdshaderinc"
#include "res://planet/orbit/sky_anvil.gdshaderinc"
#include "res://planet/orbit/sky_ochre.gdshaderinc"
#include "res://planet/orbit/sky_tidewell.gdshaderinc"

vec3 planet_extras(vec3 col, vec3 d, float e, float c1, float s1e, inout float occl, bool cube) {
	col = rime_extras(col, d, e, c1, s1e, occl, cube);
	col = anvil_extras(col, d, e, c1, s1e, occl, cube);
	col = ochre_extras(col, d, e, c1, s1e, occl, cube);
	col = tide_extras(col, d, e, c1, s1e, occl, cube);
	return col;
}
