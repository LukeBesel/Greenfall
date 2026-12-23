shader_type spatial;
// [late works] The lamplight in the Palm House at night, seen from outside: the far panes, from their inner side, hold
// the warm air of the house, and everything that grows stands dark before it. Drawn before the panes themselves; gone
// by day and for anyone inside, who looks out into the night.
render_mode unshaded, blend_mix, cull_front, depth_draw_never, shadows_disabled;

uniform float night = 0.0;
uniform vec3 lamp : source_color = vec3(1.0, 0.53, 0.18);
varying vec3 op;
varying float outside;

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }

void vertex() {
	op = VERTEX;
	vec3 e = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	outside = smoothstep(0.0, 3.0, max(max(abs(e.x) - 12.4, e.y - 16.0), max(e.z - 14.0, -20.4 - e.z)));
}

void fragment() {
	// Fullest round the lamps, thinner up in the vault; the lantern dome has a lamp of its own.
	float low = exp(-pow((op.y - 3.6) / 5.2, 2.0));
	float dome = exp(-pow((op.y - 15.6) / 3.0, 2.0));
	float level = 0.34 + 0.8 * low + 0.65 * dome;
	float seed = h21(floor(vec2(UV.x, UV.y / UV2.y)) + 3.0);
	float leaf_open = 1.0 - smoothstep(14.05, 14.2, op.z);  // not on the open door leaves
	ALBEDO = lamp * level * mix(0.9, 1.1, seed) * 1.5;
	ALPHA = clamp(night * outside * leaf_open * (0.45 + 0.45 * level), 0.0, 0.92);
}
