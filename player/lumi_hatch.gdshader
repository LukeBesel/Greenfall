shader_type spatial;
// The glass already set into Lumi's rear door. The little centre lamp is a real part of the
// door. Catch its light on the glass, and mirror the chest's fill line along the bottom edge.
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 gauge_color : source_color = vec4(0.25, 0.886, 0.94, 1.0);
uniform float fill : hint_range(0.0, 1.0) = 0.0;
uniform float pulse : hint_range(0.0, 1.0) = 0.0;
uniform float power = 1.0;
// Shapes beside colours: a notch where the Perfect band starts (0 = none), a slit when overfull.
uniform float band_mark : hint_range(0.0, 1.0) = 0.0;
uniform float over_mark : hint_range(0.0, 1.0) = 0.0;

varying vec2 panel;
varying float front;

void vertex() {
	// Hatch-local metres, measured from its top hinge in aurora.glb, independent of atlas packing.
	panel = (VERTEX.xy + vec2(0.0, 0.076)) / vec2(0.055, 0.05);
	front = smoothstep(0.55, 0.98, NORMAL.z);
}

void fragment() {
	vec2 p = panel;
	// At the follow camera the whole display can be six pixels wide. Filter the bar in both axes.
	vec2 aa = clamp(fwidth(p) * 0.5, vec2(0.012), vec2(0.4));
	float strip = 1.0 - smoothstep(0.14 - aa.y, 0.14 + aa.y, abs(p.y + 0.52));
	float edge = mix(-0.74, 0.74, fill);
	float bar = strip * max(0.0, smoothstep(-0.74 - aa.x, -0.74 + aa.x, p.x)
		- smoothstep(edge - aa.x, edge + aa.x, p.x));
	if (band_mark > 0.0) {
		float notch = 1.0 - smoothstep(0.03, 0.03 + aa.x, abs(p.x - mix(-0.74, 0.74, band_mark)));
		notch *= 1.0 - smoothstep(0.26 - aa.y, 0.26 + aa.y, abs(p.y + 0.52));
		bar = mix(bar, 1.0 - bar, notch);
		bar *= 1.0 - over_mark * (1.0 - smoothstep(0.04, 0.04 + aa.y, abs(p.y + 0.52)));
	}
	float glow = exp(-dot(p, p) * 4.2) * (0.06 + pulse * 1.1);
	// A soft diagonal highlight from the sky moves with the viewing angle as the door opens.
	float band = p.y + 0.5 * p.x - 0.62 + dot(NORMAL, VIEW) * 0.38;
	float reflection = exp(-band * band * 24.0);
	ALBEDO = vec3(0.008, 0.013, 0.022) + vec3(0.042, 0.056, 0.074) * reflection;
	ROUGHNESS = 0.17;
	METALLIC = 0.22;
	CLEARCOAT = 0.36;
	CLEARCOAT_ROUGHNESS = 0.1;
	EMISSION = gauge_color.rgb * (bar + glow) * power * front;
}
