shader_type spatial;
// The tracks of the small turtles: a flat ribbon on the sand for each, drawn no further than it has walked.
//   UV = metres walked, -1 .. 1 across   UV2.x = when it is there (s)
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float now = 0.0;
uniform vec3 dark : source_color = vec3(0.1, 0.12, 0.17);
varying float z;
varying vec2 at;
varying float born;

void vertex() {
	z = VERTEX.z;
	at = UV;
	born = UV2.x;
	VERTEX += normalize(CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz) * 0.014;  // clear of the sand, and still over it
}

void fragment() {
	float side = at.y > 0.0 ? 0.5 : 0.0;
	float step_ = abs(fract(at.x / 0.085 + side) - 0.5) * 2.0;
	float o = (abs(at.y) - 0.62) / 0.26;
	float dent = exp(-o * o) * (1.0 - smoothstep(0.25, 0.75, step_));
	float belly = exp(-at.y * at.y / 0.05) * 0.35;
	ALBEDO = dark;
	// All of them begin at the nest and lie over each other there: laid on at full strength they were one black hole.
	float alone = mix(0.12, 0.7, smoothstep(0.2, 1.8, at.x));
	ALPHA = alone * (dent * 0.55 + belly * 0.5) * smoothstep(born, born + 0.25, now) * smoothstep(-1.95, -1.4, z);
}
