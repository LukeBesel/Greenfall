shader_type spatial;
// The coloured light behind the glass wheel, lying on the sand. Drawn a little nearer to the camera
// than it is, so that no unevenness of the ground hides it.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;

void vertex() {
	vec3 at = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX = at * (1.0 - min(0.6 / max(length(at), 1.0), 0.2));
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	ALBEDO = COLOR.rgb * COLOR.rgb;
	ALPHA = COLOR.a;
}
