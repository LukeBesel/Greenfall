shader_type spatial;
// The soft dark edge where a thing stands on the ground (planet/ground_shade.gd), for the Low preset:
// it has no ambient occlusion and no moon shadows, so tubs, benches, bins and parked cars floated at
// night. One flat quad a thing, all of a yard's or a town's in one MultiMesh.
//   INSTANCE_CUSTOM  xy half size of the thing in metres, z how far the shade spills, w 1 round .. 0 square
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

uniform float strength = 0.62;
uniform float reach_m = 46.0;  // gone at this distance: a few pixels there

varying vec2 at;
varying flat vec4 shape;
varying float near;

void vertex() {
	shape = INSTANCE_CUSTOM;
	at = VERTEX.xz * 2.0 * (shape.xy + shape.z);
	vec3 seen = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	near = 1.0 - smoothstep(reach_m * 0.6, reach_m, length((MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz));
	// Far ones shrink to nothing. The others lie a hand's width nearer the eye than the ground under
	// them: kerbs and paving are not level with each other.
	POSITION = near > 0.0 ? PROJECTION_MATRIX * vec4(seen * (1.0 - min(0.12 / max(length(seen), 0.2), 0.3)), 1.0) : vec4(2.0, 2.0, 2.0, 1.0);
}

void fragment() {
	vec2 q = abs(at) - shape.xy;
	float square_d = length(max(q, vec2(0.0)));
	float round_d = max(length(at) - shape.x, 0.0);
	float d = mix(square_d, round_d, shape.w) / max(shape.z, 0.001);
	float s = clamp(1.0 - d, 0.0, 1.0);
	ALBEDO = vec3(0.012, 0.013, 0.016);
	ALPHA = strength * near * s * s;
}
