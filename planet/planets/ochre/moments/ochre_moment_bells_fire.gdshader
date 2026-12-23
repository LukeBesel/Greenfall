shader_type spatial;
// The furnace's window: fire behind it, in the colour of the glass that is in the pot.
render_mode unshaded, shadows_disabled;

uniform vec3 tint : source_color = vec3(1.0, 0.4, 0.12);
uniform float power = 0.5;

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float swirl = sin(UV.x * 9.0 + TIME * 0.5 + sin(UV.y * 7.0 - TIME * 0.35)) * 0.5 + 0.5;
	vec3 core = mix(tint, vec3(1.0, 0.93, 0.8), 0.45);
	vec3 c = mix(core, tint, smoothstep(0.0, 0.75, d + swirl * 0.25));
	ALBEDO = c * power * mix(1.25, 0.6, smoothstep(0.3, 1.0, d));
}
