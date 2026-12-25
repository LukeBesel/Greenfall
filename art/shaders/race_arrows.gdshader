shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
// The arrows on the ground that lead to a race's next gate (planet/races/race_guide.gd), one MultiMesh of
// flat sheets. Each reads like road paint: it lies over kerbs, litter and bumps up to `over_m` high, where a
// plain sheet would be cut to pieces, and everything taller stands in front of it.
// INSTANCE_CUSTOM.x: how strong.

uniform vec3 tint : source_color = vec3(0.35, 1.0, 0.55);
uniform float over_m = 0.35;
uniform float reach_m = 3.0;  // and no farther in front of it than this: Lumi's feet are not a kerb
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

varying flat float show;
varying flat vec3 up;

void vertex() {
	show = INSTANCE_CUSTOM.x;
	up = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}

void fragment() {
	// What stands at this pixel, and how high over the arrow's own sheet.
	float raw = texture(depth_tex, SCREEN_UV).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	raw = raw * 2.0 - 1.0;
	#endif
	vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	vec3 there = q.xyz / q.w;
	float before = length(VERTEX) - length(there);
	float over = max(dot(there - VERTEX, up) - over_m, before - reach_m);
	float seen = before <= 0.02 ? 1.0 : 1.0 - smoothstep(-0.06, 0.06, over);
	// One chevron, its rim in the same sheet; the edges are as soft as a pixel, so far ones don't flicker.
	float x = abs(UV.x * 2.0 - 1.0);
	float v = (1.0 - UV.y) - (1.0 - x) * 0.5;
	float d = max(abs(v - 0.23) - 0.17, (x - 0.86) * 0.7);
	float px = fwidth(d);
	float body = 1.0 - smoothstep(-px, px, d);
	float rim = 1.0 - smoothstep(0.055 - px, 0.055 + px, d);
	ALBEDO = mix(vec3(0.01, 0.07, 0.06), mix(tint, vec3(1.0), 0.18), body);
	ALPHA = max(body * 0.92, rim * 0.5) * show * seen;
}
