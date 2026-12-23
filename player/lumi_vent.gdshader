shader_type spatial;
// The four glass lamps in the helmet vent share a surface with the cheek
// lamps. Use it for a status strip that can be read over Lumi's shoulder.
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 lamp : source_color = vec4(0.97, 0.69, 0.035, 1.0);
uniform vec4 gauge_color : source_color = vec4(0.25, 0.886, 0.94, 1.0);
uniform float fill : hint_range(0.0, 1.0) = 0.0;
// Pickup, ram pressure, open hatch, core power.
uniform vec4 action = vec4(0.0, 0.0, 0.0, 1.0);
// Shapes beside colours: a notch where the Perfect band starts (0 = none), a slit when overfull.
uniform float band_mark : hint_range(0.0, 1.0) = 0.0;
uniform float over_mark : hint_range(0.0, 1.0) = 0.0;
varying vec3 lens;

void vertex() {
	// aurora.glb places its four amber lenses at +/-30 and +/-110 mm.
	// Scale only the lamp covers, within the recessed 400 x 78 mm vent.
	// The lights on the cheeks and the distant merged body retain their shape.
	lens = vec3(0.0);
	if (abs(VERTEX.y - 0.375) < 0.008 && abs(VERTEX.z - 0.2883) < 0.007) {
		float outer = step(0.07, abs(VERTEX.x));
		float side = sign(VERTEX.x);
		float x = VERTEX.x - side * mix(0.03, 0.11, outer);
		VERTEX.x = side * mix(0.043, 0.129, outer) + x * 3.65;
		VERTEX.y = 0.375 + (VERTEX.y - 0.375) * 3.55;
		VERTEX.z += 0.015 - 0.005 * outer;
		lens = vec3(VERTEX.x / 0.331 + 0.5, (VERTEX.y - 0.375) / 0.025, 1.0);
	}
}

void fragment() {
	float aa = clamp(fwidth(lens.x) * 0.5, 0.003, 0.07);
	float full = 1.0 - smoothstep(fill - aa, fill + aa, lens.x);
	float glow = 1.0 - 0.4 * abs(lens.y);
	float stamp = smoothstep(0.0, 0.11, action.y - abs(lens.x - 0.5) * 1.6);
	vec3 colour = mix(lamp.rgb * 0.16, gauge_color.rgb, full);
	if (band_mark > 0.0) {
		// Dark on a lit lamp, light on a dim one, so the mark is there before the load reaches it.
		float notch = 1.0 - smoothstep(0.014, 0.014 + aa * 2.0, abs(lens.x - band_mark));
		colour = mix(colour, mix(lamp.rgb * 0.9, vec3(0.0), full), notch);
		float soft = clamp(fwidth(lens.y), 0.02, 0.5);
		colour *= 1.0 - over_mark * (1.0 - smoothstep(0.24, 0.24 + soft, abs(lens.y)));
	}
	colour = mix(colour, lamp.rgb * 1.35, stamp);
	colour += gauge_color.rgb * (action.x * 0.65 + action.z * 0.9);
	vec3 light = mix(lamp.rgb, colour * glow * 1.22, lens.z);
	ALBEDO = light * 0.12 + vec3(0.012, 0.018, 0.021);
	ROUGHNESS = 0.27;
	METALLIC = 0.31;
	EMISSION = light * action.w;
}
