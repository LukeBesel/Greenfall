shader_type spatial;
// The ring round each pipe of the wind organ: painted steel that glows warm while its pipe sounds
// (INSTANCE_CUSTOM.x, 0 to 1).
varying float glow;

void vertex() {
	glow = INSTANCE_CUSTOM.x;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.5;
	EMISSION = mix(COLOR.rgb, vec3(1.0, 0.72, 0.38), 0.6) * glow * 2.4;
}
