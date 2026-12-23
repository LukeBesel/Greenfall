shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The light of a lamp of Ochre's lamp line (ochre_lamp_line.gd): a soft dot that faces the camera and
// keeps a few pixels from far off, so a lit road shows from the rocket.
// INSTANCE_CUSTOM.x: metres from the depot along the roads.

uniform vec3 warm : source_color = vec3(1.0, 0.62, 0.24);
uniform float dark = 0.0;     // 0 day, 1 night
uniform float full = 0.0;     // 1 once the switch is thrown
uniform float wave_m = -1.0;  // the switch: only lamps nearer than this are lit (under 0: all)

varying float v_on;

// The switch's film and the nights after it: the lamps carry farther.
float full_or_wave() {
	return max(full, step(0.0, wave_m));
}

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float far_m = distance(at, CAMERA_POSITION_WORLD);
	float size = 1.0 + 0.25 * full + min(far_m * mix(0.008, 0.0125, full_or_wave()), 22.0);
	v_on = wave_m < 0.0 ? 1.0 : 1.0 - smoothstep(wave_m - 60.0, wave_m, INSTANCE_CUSTOM.x);
	// The newest lamps of the wave flare a little.
	float front = wave_m < 0.0 ? 0.0 : smoothstep(wave_m - 260.0, wave_m - 60.0, INSTANCE_CUSTOM.x) * v_on;
	size *= (1.0 + 0.7 * front) * step(0.01, v_on);
	mat4 face = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], vec4(at, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * face * mat4(vec4(size, 0.0, 0.0, 0.0), vec4(0.0, size, 0.0, 0.0), vec4(0.0, 0.0, size, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float core = 1.0 - smoothstep(0.05, 0.2, r);
	float halo = pow(max(0.0, 1.0 - r), 2.6);
	float a = core + halo * mix(0.35, 0.75, dark) * (1.0 + 0.3 * full);
	ALBEDO = mix(warm, vec3(1.0, 0.86, 0.6), core) * mix(1.6, 2.6, core);
	ALPHA = clamp(a, 0.0, 1.0) * v_on;
}
