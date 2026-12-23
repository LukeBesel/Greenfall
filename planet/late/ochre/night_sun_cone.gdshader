shader_type spatial;
// [late] The light falling from the lens to the ground: a faint skirt, thin at its edges.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float night = 0.0;
uniform vec3 warm : source_color = vec3(1.0, 0.6, 0.27);
varying float h;
void vertex() { h = UV.y; }
void fragment() {
	float edge = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 3.2);
	ALBEDO = warm;
	ALPHA = night * edge * pow(clamp(h / 60.0, 0.0, 1.0), 1.6) * smoothstep(62.0, 54.0, h) * 0.34;
}
