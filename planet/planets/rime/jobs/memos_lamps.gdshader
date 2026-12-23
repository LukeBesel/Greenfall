shader_type spatial;
// A row of small lamps in one draw (memos_props.gd lamp_row): the first `lit` of them burn.
uniform float lit : hint_range(0.0, 1.0) = 0.0;
uniform vec3 glow : source_color = vec3(1.0, 0.76, 0.42);
varying flat float on;

void vertex() {
	on = step(INSTANCE_CUSTOM.x, lit);
}

void fragment() {
	ALBEDO = mix(vec3(0.16, 0.17, 0.19), glow, on);
	ROUGHNESS = 0.4;
	EMISSION = glow * on * 1.5;
}
