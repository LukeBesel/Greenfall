shader_type spatial;
// [tw-finish] A lighthouse's beam in the finish set: a long thin cone along -Z from the lantern, gone well
// before its end.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.95, 0.82);
uniform float energy = 0.3;
uniform float length_m = 95.0;

varying float along;

void vertex() {
	along = 0.5 - VERTEX.y / length_m;  // 0 at the lantern (the cylinder's top)
}

void fragment() {
	float edge = abs(dot(NORMAL, VIEW));
	float a = pow(edge, 2.2) * exp(-along * 2.6) * pow(1.0 - along, 1.5) * smoothstep(0.0, 0.02, along);
	ALBEDO = color * a * energy;
}
