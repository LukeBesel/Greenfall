shader_type spatial;
// Glass that ran into a mould from left to right (filled 0..1 along x from x0 to x1) and never went quite cold.

uniform float filled : hint_range(0.0, 1.2) = 1.2;
uniform float x0 = -3.0;
uniform float x1 = 3.0;
uniform float heat = 1.0;
varying vec3 at;

void vertex() { at = VERTEX; }

void fragment() {
	float k = (at.x - x0) / (x1 - x0);
	if (k > filled) { discard; }
	float fresh = 1.0 - smoothstep(0.0, 0.25, filled - k) ;
	float slow = 0.5 + 0.5 * sin(TIME * 0.6 + at.x * 1.1);
	vec3 amber = mix(vec3(0.95, 0.2, 0.015), vec3(1.0, 0.4, 0.06), slow * 0.7);
	ALBEDO = amber * 0.32;
	EMISSION = mix(amber * (0.55 + 0.25 * slow), vec3(1.0, 0.8, 0.45) * 1.7, fresh * step(filled, 1.15)) * heat;
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
}
