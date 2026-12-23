shader_type spatial;
// Lamps, hot steel and slag of the base jobs (foundry_job_props.gd). The kit's trim mixes white into
// its colour and washes out to cream on faces this big in Anvil's daylight; this one keeps its colour.
render_mode diffuse_burley, specular_schlick_ggx;
uniform float energy = 1.1;
varying vec3 glow;

void vertex() {
	glow = CUSTOM0.rgb;
}

void fragment() {
	ALBEDO = glow * 0.3;
	ROUGHNESS = 0.7;
	SPECULAR = 0.2;
	EMISSION = glow * energy;
}
