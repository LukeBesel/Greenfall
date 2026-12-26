shader_type spatial;
// The night sky over the beach of the small turtles (night() is in the include).
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "res://art/shaders/vision_noise.gdshaderinc"
#include "res://art/shaders/visions/tidewell_turtles_night.gdshaderinc"
varying vec3 dir;

void vertex() {
	dir = VERTEX;
}

void fragment() {
	ALBEDO = night(normalize(dir), 1.0);
}
