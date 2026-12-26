shader_type spatial;
// The wet road a great snail leaves on the sand (Ochre's vision "The first roads"): a thin skin that
// holds the light of the sky, brightest where it is looked at along the ground. The sun dries it from
// the snail's end towards us.
//   UV.x = across (-1 .. 1), UV.y = metres along it
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled;
#include "res://art/shaders/vision_noise.gdshaderinc"

uniform float now = 0.0;
uniform float head = 0.0;                 // how far along it the snail has come, metres
uniform vec2 dries = vec2(18.0, 0.0);     // second it dries at its start, and how much later or sooner a metre on
uniform vec3 sky : source_color = vec3(0.62, 0.78, 1.0);
uniform float power = 1.0;

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 g = wp.xz;
	float ragged = (vn2(g * 1.4) - 0.5) * 0.5 + (vn2(g * 4.3) - 0.5) * 0.2;
	float a = 1.0 - smoothstep(0.5, 0.95, abs(UV.x) + ragged);
	a *= 1.0 - smoothstep(head - 1.4, head, UV.y);
	a *= smoothstep(0.0, 2.0, UV.y);
	a *= 1.0 - smoothstep(0.4, 3.0, now - dries.x - dries.y * UV.y);
	float flat_on = clamp(-normalize(wp - CAMERA_POSITION_WORLD).y, 0.0, 1.0);
	float glance = pow(1.0 - flat_on, 2.5);
	float film = vfbm(g * vec2(1.7, 1.7) + 3.0);
	float shine = (0.3 + 0.9 * glance) * (0.55 + 0.8 * smoothstep(0.3, 0.68, film));
	ALBEDO = min(sky * shine * power, vec3(1.4));
	ALPHA = clamp(a * (0.32 + 0.6 * glance), 0.0, 1.0);
}
