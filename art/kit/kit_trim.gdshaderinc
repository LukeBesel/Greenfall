// [kit] Emissive trims/lenses with their glow colour per vertex (CUSTOM0.rgb, set by KitMesh.Builder),
// so every trim on a building is one draw call. powered = 0 gives dark frosted plastic.
render_mode diffuse_burley, specular_schlick_ggx;
uniform float powered = 1.0;
uniform float energy = 2.2;
varying vec3 glow;

#ifdef OPENS_FOR_LUMI
#include "res://art/kit/lumi_sight.gdshaderinc"
#endif

void vertex() {
	glow = CUSTOM0.rgb;
}

void fragment() {
#ifdef OPENS_FOR_LUMI
	if (!IN_SHADOW_PASS && hides_lumi(VERTEX, FRAGCOORD.xy)) {
		discard;
	}
#endif
	vec3 off = mix(glow * 0.22, vec3(0.11), 0.55);
	ALBEDO = mix(off, mix(glow, vec3(1.0), 0.4) * 0.6, powered);
	ROUGHNESS = mix(0.5, 0.3, powered);
	// Brightest where it faces you, its own colour at the rim: lit evenly, a bulb is a flat white disc.
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	EMISSION = glow * energy * powered * mix(0.35, 1.0, face * face);
}
