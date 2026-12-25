shader_type spatial;
// Small things that come one after another along a line: leaves up a column, lamps along a bridge
// (machines_b_props.gd row()). grow 0..1 shows them in the order of INSTANCE_CUSTOM.x.
render_mode cull_disabled, diffuse_lambert_wrap;
uniform float grow = 0.0;
uniform float glow = 0.0;
uniform float shake = 0.0;
varying vec3 paint;

void vertex() {
	float k = smoothstep(INSTANCE_CUSTOM.x, INSTANCE_CUSTOM.x + 0.07, grow * 1.07);
	VERTEX *= k;
	VERTEX.x += shake * sin(TIME * 17.0 + INSTANCE_CUSTOM.y * 40.0) * VERTEX.y;
	paint = COLOR.rgb;
}

void fragment() {
	ALBEDO = paint;
	ROUGHNESS = 0.75;
	EMISSION = paint * glow;
}
