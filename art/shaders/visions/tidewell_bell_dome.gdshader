shader_type spatial;
// The fog all round, above the horizon and mirrored below it.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "res://art/shaders/vision_noise.gdshaderinc"
#include "res://art/shaders/visions/tidewell_bell_air.gdshaderinc"
varying vec3 dir;

void vertex() {
	dir = VERTEX;
}

void fragment() {
	ALBEDO = air(normalize(dir));
}
