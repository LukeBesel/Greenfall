shader_type spatial;
// [tw-finish] A shaft of sunlight standing in the water: a tall card turned to the camera about its own axis,
// soft at the sides, gone before the bed, slowly brighter and dimmer as the waves pass over it.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://planet/planets/tidewell/finish_lib.gdshaderinc"

uniform float gain = 0.30;

varying float seed;
varying vec3 wpos;

void vertex() {
	seed = INSTANCE_CUSTOM.r;
	vec3 o = MODEL_MATRIX[3].xyz;
	float wide = length(MODEL_MATRIX[0].xyz);
	float tall = length(MODEL_MATRIX[1].xyz);
	vec3 axis = normalize(sun_dir + vec3(0.0, 0.9, 0.0));
	vec3 side = normalize(cross(axis, CAMERA_POSITION_WORLD - o));
	wpos = o + axis * (VERTEX.y - 0.5) * tall + side * VERTEX.x * wide * (1.35 - 0.5 * VERTEX.y);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(wpos, 1.0)).xyz;
}

void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float s = across * across * (3.0 - 2.0 * across);
	s *= 0.55 + 0.45 * vnoise(vec2(UV.x * 5.0 + seed * 40.0, clock * 0.22 + seed * 9.0));
	float down = smoothstep(1.0, 0.25, UV.y) * smoothstep(0.0, 0.04, UV.y);
	float beat = 0.45 + 0.55 * vnoise(vec2(seed * 91.0, clock * 0.32));
	float dist = distance(CAMERA_POSITION_WORLD, wpos);
	ALBEDO = vec3(0.42, 0.95, 0.82) * s * down * beat * gain * under_clean * mood.y * smoothstep(0.8, 4.0, dist) * exp(-dist * 0.035);
}
