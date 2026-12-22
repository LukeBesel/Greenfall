shader_type spatial;
// The dome round a vision (story/vision_scenes.gd).
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "res://art/shaders/vision_noise.gdshaderinc"
#include "res://art/shaders/vision_sky.gdshaderinc"
varying vec3 dir;

void vertex() {
	dir = VERTEX;
}

void fragment() {
	ALBEDO = vsky(normalize(dir), TIME, 1.0);
}
