shader_type spatial;
// [ochre-finish] Sand blowing over the dead pit in the film's first pictures: a few wide soft sheets,
// one behind the other, `amount` 0 once the water is there.
render_mode unshaded, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
#include "res://story/finish/ochre_finish_lib.gdshaderinc"

uniform float amount = 0.0;
uniform float time_s = 0.0;
uniform float seed = 0.0;
uniform float speed = 0.03;
uniform vec3 tint : source_color = vec3(0.86, 0.66, 0.46);

void fragment() {
	vec2 q = vec2(UV.x * 3.0 + time_s * speed + seed, UV.y * 1.3 + seed * 3.0);
	float a = fbm(q * vec2(1.4, 2.6) + fbm(q * 1.7) * 0.8);
	a = smoothstep(0.34, 0.8, a);
	float low = smoothstep(0.0, 0.75, UV.y) * smoothstep(1.0, 0.86, UV.y);
	float ends = smoothstep(0.0, 0.2, UV.x) * smoothstep(1.0, 0.8, UV.x);
	ALBEDO = tint;
	ALPHA = a * low * ends * amount;
}
