shader_type spatial;
// The lit lamps of piers, channel marks and posts mirrored in the evening sea (sea_looks.gd): laid over
// the water hexes round them, only while it is dusk or night. Each lamp shows where a ripple leans just
// so that it throws the lamp's light at the eye, which draws the long broken streak of calm water by
// itself, short from above and long from low down.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform int count = 0;
uniform vec4 lamps[8];  // xyz the lamp from the node's middle, w how strong
uniform vec4 tones[8];  // rgb its colour
uniform vec3 up = vec3(0.0, 1.0, 0.0);
uniform vec3 home = vec3(0.0);  // where the node stands: the ripples stay put when it moves on with Lumi
uniform float night = 0.0;
uniform float far_m = 58.0;

varying vec3 at;
varying flat vec3 eye;

void vertex() {
	at = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

// The slope of small wind ripples, 3.1, 1.7, 0.9 and 0.55 m long, as a vector along the water.
vec3 ripples(vec3 p, float t, float near) {
	vec3 g = vec3(0.71, 0.12, 0.69) * 0.024 * cos(dot(p, vec3(0.71, 0.12, 0.69)) * 2.03 - t * 2.1);
	g += vec3(-0.35, 0.62, 0.70) * 0.026 * cos(dot(p, vec3(-0.35, 0.62, 0.70)) * 3.7 - t * 2.9 + 1.7);
	g += vec3(0.88, -0.45, 0.15) * 0.028 * near * cos(dot(p, vec3(0.88, -0.45, 0.15)) * 7.0 - t * 4.0 + 3.1);
	g += vec3(-0.6, -0.5, 0.62) * 0.024 * near * cos(dot(p, vec3(-0.6, -0.5, 0.62)) * 11.4 - t * 5.1 + 0.6);
	return g - up * dot(g, up);
}

void fragment() {
	vec3 v = eye - at;
	float away = length(v);
	v /= away;
	float near = 1.0 - smoothstep(14.0, 40.0, away);  // past it a ripple is less than a pixel: a smooth streak
	vec3 slope = ripples(at + home, TIME, near);
	float spread = mix(0.0052, 0.0016, near);
	vec3 sum = vec3(0.0);
	for (int i = 0; i < count; i++) {
		vec3 l = lamps[i].xyz - at;
		float d = length(l);
		vec3 h = v + l / d;
		vec3 miss = h / max(dot(h, up), 0.02) - up - slope;
		float hit = exp(-dot(miss, miss) / spread);
		float skim = 1.0 - clamp(dot(v, normalize(h)), 0.0, 1.0);
		float skim2 = skim * skim;
		sum += tones[i].rgb * (lamps[i].w * hit * (0.04 + 0.96 * skim2 * skim2 * skim) / (1.0 + d / 12.0));
	}
	ALBEDO = min(sum * 3.0 * night, vec3(1.6)) * (1.0 - smoothstep(far_m * 0.7, far_m, away));
}
