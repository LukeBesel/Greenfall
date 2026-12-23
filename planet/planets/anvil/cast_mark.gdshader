shader_type spatial;
// Where the crane's hook hangs, on the ground (cast_props.gd land_mark): the hook's soft shadow and a chalk
// ring round it. `near` 0..1 = how close the load is to the ground, `good` 1 = over its place.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://planet/planets/anvil/cast_lib.gdshaderinc"

uniform float near = 0.0;
uniform float good = 0.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float shade = (1.0 - smoothstep(0.1, mix(0.8, 0.55, near), r)) * mix(0.35, 0.6, near);
	float n = vn(p * 21.0);
	float px = fwidth(r);
	float ring = 1.0 - smoothstep(0.03, 0.03 + px, abs(r - 0.86));
	float bars = (1.0 - smoothstep(0.03, 0.03 + px, min(abs(p.x), abs(p.y)))) * step(0.68, r) * step(r, 0.97);
	float chalk = max(ring, bars) * (0.62 + 0.38 * n);
	vec3 c = mix(vec3(0.82, 0.8, 0.74), vec3(0.36, 0.66, 0.36), good);
	ALBEDO = mix(vec3(0.02, 0.016, 0.014), c * 0.8, chalk);
	ALPHA = max(shade, chalk * 0.85) * step(r, 0.98);
}
