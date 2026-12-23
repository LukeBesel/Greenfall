shader_type spatial;
// A puddle a passing shower leaves on the ground (systems/event_props.gd puddle()): dark water that
// mirrors the sky's own colours, more at a low angle, with a slow sheen. Unlit on purpose: a shower
// lays nine of these round Lumi, and lit see-through discs ran every lamp nearby for each of their
// pixels. All puddles share one material, and the sheen runs on TIME, so nothing is sent each frame.
render_mode unshaded, depth_draw_never, shadows_disabled;

// The sky as the ground's own puddles mirror it (SphereWater.sky_params).
uniform vec3 sky_hor = vec3(0.6, 0.66, 0.74);
uniform vec3 sky_zen = vec3(0.3, 0.42, 0.62);
uniform float sky_day : hint_range(0.0, 1.0) = 1.0;
uniform float shimmer : hint_range(0.0, 1.0) = 1.0;  // 0 with reduced motion

varying flat float phase;

void vertex() {
	phase = fract(dot(MODEL_MATRIX[3].xyz, vec3(0.37, 0.53, 0.71))) * 6.2832;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float turn = atan(q.y, q.x);
	float r = length(q) * (1.06 + 0.05 * sin(turn * 3.0 + phase) + 0.03 * sin(turn * 5.0 - phase * 2.0));
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float grazing = 1.0 - ndv;
	float mirror = 0.16 + 0.84 * grazing * grazing * grazing;
	vec3 sky = mix(sky_hor, sky_zen, smoothstep(0.0, 0.6, ndv));
	float sheen = 0.22 + 0.1 * shimmer * sin(TIME * 2.3 + phase + r * 2.0);
	ALBEDO = vec3(0.02, 0.026, 0.034) + sky * mirror * 0.42 + vec3(0.2, 0.42, 0.85) * sheen * mix(0.4, 0.62, sky_day);
	ALPHA = 0.72 * (1.0 - smoothstep(0.86, 1.0, r));
}
