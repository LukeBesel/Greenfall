shader_type spatial;
// One stretch of the sunbeam that is handed from mirror to mirror (Ochre's vision "Tea by
// sunlight"): a soft band that always turns its flat side to the eye and grows from `from` to `to`.
//   UV.x = across (-1 .. 1), UV.y = along (0 .. 1)
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
#include "res://art/shaders/vision_noise.gdshaderinc"

uniform float now = 0.0;
uniform vec3 from = vec3(0.0);
uniform vec3 to = vec3(0.0, 0.0, -1.0);
uniform float reach = 0.0;      // how much of the way it has come, 0 .. 1
uniform float width = 0.16;     // half of it, metres
uniform vec3 tint : source_color = vec3(1.0, 0.8, 0.48);
uniform float power = 0.6;

varying vec3 lp;

void vertex() {
	vec3 p = mix(from, to, UV.y * reach);
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 side = cross(to - from, eye - p);
	side = length(side) > 0.0001 ? normalize(side) : vec3(0.0, 1.0, 0.0);
	lp = p;
	VERTEX = p + side * UV.x * width;
}

void fragment() {
	float x = abs(UV.x);
	float core = exp(-x * x * 26.0) * 0.85 + exp(-x * x * 5.0) * 0.3;
	core *= 1.0 - smoothstep(0.75, 1.0, x);
	// Dust drifts slowly through it.
	float dust = 0.72 + 0.5 * vn3(lp * 1.7 + vec3(now * 0.12, now * 0.07, 0.0));
	ALBEDO = tint;
	ALPHA = clamp(core * dust * power * smoothstep(0.0, 0.05, reach), 0.0, 1.0);
}
