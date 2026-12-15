shader_type spatial;
// A short column of light inside the hover ring. Both sides of the
// tapered shell contribute, fading together at a grazing angle.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 jet : source_color = vec4(0.25, 0.886, 0.94, 1.0);
varying float fall;

void vertex() {
	// CylinderMesh reserves part of its UVs for caps, even on an open tube.
	// Measure the full drop from the nozzle on the one-metre source mesh.
	fall = clamp(0.5 - VERTEX.y, 0.0, 1.0);
}

void fragment() {
	float centre = smoothstep(0.14, 0.96, abs(dot(NORMAL, VIEW)));
	float hot = (1.0 - smoothstep(0.0, 0.41, fall)) * centre;
	float falloff = 1.0 - smoothstep(0.0, 0.97, fall);
	ALBEDO = mix(jet.rgb, vec3(1.0), 0.15 * hot);
	ALPHA = (0.45 + 0.23 * hot) * falloff * centre * jet.a;
}
