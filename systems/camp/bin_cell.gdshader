shader_type spatial;
// The robot energy cells on the trash bin's sides and the cables that feed its fire
// (systems/camp/bin_fire.gd). UV2.x: 0 casing, 1 energy; UV2.y: how far along its way the energy is,
// 0 at the foot of the cell, 1 where the cable reaches the fire.
render_mode cull_back;

uniform vec3 energy : source_color = vec3(0.25, 0.84, 0.9);
uniform float charge = 1.0;  // how far the energy has come (0 to 1)
uniform float flare = 0.0;
uniform float drift = 1.0;

void fragment() {
	float live = step(0.5, UV2.x) * step(UV2.y, charge) * step(0.001, charge);
	float pulse = smoothstep(0.72, 1.0, fract(UV2.y * 2.5 - TIME * 0.45 * drift)) * drift;
	ALBEDO = mix(COLOR.rgb, energy * 0.12, step(0.5, UV2.x));
	METALLIC = 0.35 * (1.0 - step(0.5, UV2.x));
	ROUGHNESS = 0.45;
	EMISSION = energy * live * (0.62 + 0.6 * pulse + 0.5 * flare);
}
