shader_type spatial;
// [g8film] Painted metal in the ark's seed vault (walls, the planter table, the tray, lamp shades):
// Settler shell white that has been lived with for three hundred years. Grime climbs from the
// floor (object-space height y_low .. y_high), faint drip streaks run down from the top edge, and
// the paint is a little rougher where it is dirty. No texture: the film sees it from 1 to 6 m.
uniform vec4 paint : source_color = vec4(0.85, 0.82, 0.77, 1.0);
uniform vec4 grime : source_color = vec4(0.36, 0.31, 0.26, 1.0);
uniform float y_low = 0.0;
uniform float y_high = 1.0;
uniform float grime_amt : hint_range(0.0, 1.0) = 0.55;
uniform float streaks = 40.0;
varying vec3 lp;

float h1(float x) {
	return fract(sin(x * 91.7) * 43758.5453);
}

void vertex() {
	lp = VERTEX;
}

void fragment() {
	float h = clamp((lp.y - y_low) / max(0.001, y_high - y_low), 0.0, 1.0);
	float a = atan(lp.x, lp.z) * streaks / 6.2831853;
	float cell = floor(a);
	float in_cell = abs(fract(a) - 0.5);
	// From the floor up: strongest in the bottom fifth, gone by the middle.
	float low = pow(1.0 - smoothstep(0.0, 0.55, h), 2.0);
	// From the top edge down: a few thin drips of different lengths.
	float len = 0.15 + 0.5 * h1(cell + 7.0);
	float drip = step(0.72, h1(cell)) * (1.0 - smoothstep(0.0, 0.18, in_cell)) * smoothstep(1.0 - len, 1.0, h) * 0.5;
	float d = clamp((low + drip) * grime_amt, 0.0, 1.0);
	ALBEDO = mix(paint.rgb, grime.rgb, d);
	ROUGHNESS = mix(0.5, 0.75, d);
	METALLIC = 0.0;
	SPECULAR = 0.4;
}
