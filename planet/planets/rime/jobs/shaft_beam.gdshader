shader_type spatial;
// The lamp's beam in the cold air: a cone, open at both ends, faint in the middle and gone at its edge.
render_mode unshaded, fog_disabled, shadows_disabled, blend_add, depth_draw_never, cull_disabled;
uniform float k = 0.34;

void fragment() {
	float v = min(UV.y * 2.0, 1.0);  // a cylinder's side has the upper half of its texture space
	float soft = abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = vec3(1.0, 0.76, 0.46) * k * soft * soft * pow(1.0 - v, 1.3) * smoothstep(0.0, 0.06, v);
}
