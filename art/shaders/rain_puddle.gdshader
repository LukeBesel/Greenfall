shader_type spatial;
// A puddle a passing shower leaves on the ground (systems/event_props.gd puddle()): dark water that
// mirrors a greyed sky, more at a low angle, with a slow swell. Unlit on purpose: a shower
// lays nine of these round Lumi, and lit see-through discs ran every lamp nearby for each of their
// pixels. All puddles share one material, and the swell runs on TIME, so nothing is sent each frame.
render_mode unshaded, depth_draw_never, shadows_disabled;

// The sky as the ground's own puddles mirror it (SphereWater.sky_params).
uniform vec3 sky_hor = vec3(0.6, 0.66, 0.74);
uniform vec3 sky_zen = vec3(0.3, 0.42, 0.62);
uniform float shimmer : hint_range(0.0, 1.0) = 1.0;  // 0 with reduced motion

varying flat float phase;

void vertex() {
	phase = fract(dot(MODEL_MATRIX[3].xyz, vec3(0.37, 0.53, 0.71))) * 6.2832;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float turn = atan(q.y, q.x);
	// Water finds the low spots: lobes of several sizes, none of them round.
	float r = length(q) * (1.27 + 0.11 * sin(turn * 2.0 + phase) + 0.08 * sin(turn * 3.0 - phase * 1.7)
			+ 0.05 * sin(turn * 7.0 + phase * 3.1) + 0.025 * sin(turn * 13.0 - phase));
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float grazing = 1.0 - ndv;
	float mirror = 0.1 + 0.9 * grazing * grazing * grazing;
	vec3 sky = mix(sky_hor, sky_zen, smoothstep(0.0, 0.6, ndv));
	sky = mix(vec3(dot(sky, vec3(0.3, 0.6, 0.1))), sky, 0.12);  // wet ground is grey, with only a hint of the sky
	float swell = 1.0 + 0.06 * shimmer * sin(TIME * 2.3 + phase + r * 9.0);
	ALBEDO = vec3(0.012, 0.013, 0.014) + sky * mirror * 0.5 * swell;
	// Shallow spots let the ground through, so it is no even film.
	float deep = 0.5 + 0.25 * sin(q.x * 6.3 + phase * 2.0 + 1.7 * sin(q.y * 4.1)) + 0.25 * sin(q.y * 7.9 - phase + 1.9 * sin(q.x * 5.3 + phase));
	// Looking down the wet ground shows through; at a low angle the sky covers it.
	ALPHA = mix(0.5, 0.85, grazing) * mix(0.45, 1.0, smoothstep(0.15, 0.7, deep)) * (1.0 - smoothstep(0.8, 1.0, r));
}
