shader_type spatial;
// [late] The lanterns along the cable of The Long Wire. INSTANCE_CUSTOM.x = metres along the ride. At night they
// burn low; each wakes as Lumi comes near and fades slowly behind him. `ride` 0..1: how much there is of him.
render_mode diffuse_burley, specular_schlick_ggx;
uniform float night = 0.0;
uniform float rider = -100.0;
uniform float ride = 0.0;
varying float s;

void vertex() {
	s = INSTANCE_CUSTOM.x;
}

void fragment() {
	float d = s - rider;
	float wake = ride * (1.0 - smoothstep(2.0, 20.0, d)) * exp(min(d, 0.0) / 38.0);
	float low = night * (0.5 + 0.06 * sin(TIME * 0.4 + s * 0.05));
	float e = max(low, wake * mix(0.5, 1.0, night));
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(vec3(0.62, 0.42, 0.24), vec3(0.9, 0.6, 0.3), e);
	ROUGHNESS = 0.3;
	EMISSION = mix(vec3(1.0, 0.48, 0.15), vec3(1.0, 0.72, 0.36), wake) * e * mix(0.7, 1.0, face) * 1.9;
}
