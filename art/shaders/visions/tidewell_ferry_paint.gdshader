shader_type spatial;
// Timber, paint and sailcloth of Tidewell's ferry vision, all coloured by vertex.
//   UV = metres along and across the boards   UV2.x how much it shines by itself   UV2.y boards 0..1
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/vision_noise.gdshaderinc"
uniform vec3 sheen : source_color = vec3(0.8, 0.5, 0.42);
varying vec3 up_v;

void vertex() {
	up_v = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	float board = floor(UV.y / 0.22);
	float across = fract(UV.y / 0.22);
	float seam = smoothstep(0.0, 0.09, across) * smoothstep(1.0, 0.91, across);
	float grain = vn2(vec2(UV.x * 1.4 + board * 7.3, UV.y * 34.0)) * 0.6 + vn2(vec2(UV.x * 5.0, UV.y * 90.0)) * 0.4;
	float tone = 0.72 + 0.4 * vh21(vec2(board, 3.0)) * 0.6 + 0.35 * grain;
	c *= mix(1.0, tone * mix(0.45, 1.0, seam), UV2.y);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	c = pow(c, vec3(1.25)) * vec3(0.72, 0.6, 0.56);  // the evening sky lights it more here
#endif
	ALBEDO = c;
	ROUGHNESS = 0.8;
	SPECULAR = 0.25;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	EMISSION = c * UV2.x + sheen * rim * 0.3 * clamp(up_v.y, 0.0, 1.0) * (0.4 + grain) * step(UV2.x, 0.01);
}
