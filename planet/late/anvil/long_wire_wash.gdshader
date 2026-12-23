shader_type spatial;
// [late] The light that furnaces, lamps and the slag throw on the steel of The Long Wire at night, added over its
// paint (material_overlay, only while it is dark). Up to 24 lamps in the model's own metres; no light nodes needed,
// so every tower is lit from its foot up. CUSTOM0.rgb = the paint.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
uniform vec4 lamp[24];    // xyz where, w how far it reaches (m)
uniform vec4 tone[24];    // rgb its colour times its strength
uniform int lamps = 0;
uniform float night = 0.0;
varying vec3 at;
varying vec3 nn;
varying vec3 paint;

void vertex() {
	at = VERTEX;
	nn = NORMAL;
	paint = CUSTOM0.rgb;
}

void fragment() {
	vec3 n = normalize(nn);
	vec3 sum = vec3(0.0);
	for (int i = 0; i < lamps; i++) {
		vec3 d = lamp[i].xyz - at;
		float l = length(d);
		float f = clamp(1.0 - l / lamp[i].w, 0.0, 1.0);
		sum += tone[i].rgb * f * f * (0.3 + 0.7 * max(dot(n, d / max(l, 0.01)), 0.0));
	}
	// Old paint gives back more of a warm light than its own dark red would: half way to grey, so it reads as amber.
	vec3 back = mix(paint, vec3(dot(paint, vec3(0.45, 0.4, 0.15))), 0.62) + 0.035;
	ALBEDO = back * sum * night;
}
