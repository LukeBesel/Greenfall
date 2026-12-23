shader_type spatial;
// [anvil-finish] Creeper on the cold stacks (finish_garden.gd): one leaf cluster an instance.
// INSTANCE_CUSTOM rgb = its green, a = when the vine gets there (0 at the foot .. 1 at the top).
render_mode cull_disabled, diffuse_burley;

uniform float climb = 0.0;       // 0 = none .. 1 = to the top
uniform float clock = 0.0;

varying vec3 v_col;
varying float v_tip;

void vertex() {
	v_col = INSTANCE_CUSTOM.rgb;
	float at = INSTANCE_CUSTOM.a;
	float g = smoothstep(at, at + 0.09, climb * 1.09);
	v_tip = COLOR.r;
	VERTEX *= g;
	VERTEX.z += sin(clock * 1.7 + at * 60.0 + VERTEX.x * 9.0) * 0.03 * COLOR.r * g;
}

void fragment() {
	ALBEDO = v_col * mix(0.55, 1.1, v_tip);
	ROUGHNESS = 0.75;
	SPECULAR = 0.25;
	BACKLIGHT = ALBEDO * 0.5;
}
