shader_type spatial;
render_mode unshaded, shadows_disabled, cull_back;
// [verdance-finish] The Wend in the film at Verdance's 100% (story/finish/verdance_finish_set.gd).
// Its reflections are the set itself, drawn once more by a camera mirrored in the water (`mirror`),
// so every window stands upside down under its own house. `clean` 0: a brown skin that shows next to
// nothing. 1: still, clear water. Light smears down towards the eye as it does on a real river.

uniform sampler2D mirror : source_color, filter_linear, repeat_disable;
uniform float clean = 0.0;
uniform float clock = 0.0;
uniform float windows = 0.0;  // how far the evening has come: extra strength for lit windows
uniform vec3 murk : source_color = vec3(0.075, 0.066, 0.052);
uniform vec3 deep : source_color = vec3(0.012, 0.03, 0.04);
uniform vec4 swimmers[6];  // xz, heading: the ducks' ripples; w 0 = none
varying vec3 site;

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

// Slope of the surface: slow swell and a finer ripple, both drifting downstream.
vec2 slope(vec2 p, float fine) {
	vec2 a = p * vec2(0.55, 0.32) + vec2(0.0, clock * 0.16);
	vec2 b = p * vec2(2.3, 1.5) + vec2(clock * 0.09, clock * 0.42);
	vec2 s = vec2(vn(a + vec2(0.7, 0.0)) - vn(a - vec2(0.7, 0.0)), vn(a + vec2(0.0, 0.7)) - vn(a - vec2(0.0, 0.7)));
	s += fine * 0.6 * vec2(vn(b + vec2(0.5, 0.0)) - vn(b - vec2(0.5, 0.0)), vn(b + vec2(0.0, 0.5)) - vn(b - vec2(0.0, 0.5)));
	return s;
}

void vertex() {
	site = VERTEX;
}

void fragment() {
	float d = length(VERTEX);
	float fine = 1.0 - smoothstep(18.0, 70.0, d);
	vec2 s = slope(site.xz, fine);
	for (int i = 0; i < 6; i++) {
		if (swimmers[i].w > 0.0) {
			// A narrow wedge behind the bird and a ring round it.
			vec2 q = site.xz - swimmers[i].xy;
			vec2 fwd = vec2(cos(swimmers[i].z), sin(swimmers[i].z));
			float back = -dot(q, fwd);
			float side = abs(q.x * fwd.y - q.y * fwd.x);
			float arm = exp(-pow((side - max(back, 0.0) * 0.34) * 5.0, 2.0)) * smoothstep(-0.2, 0.3, back) * exp(-max(back, 0.0) * 0.5);
			s += fwd.yx * arm * 0.5 * sin(back * 9.0 - clock * 3.0) * swimmers[i].w;
		}
	}
	float near_k = 1.0 / (1.0 + d * 0.035);
	vec2 uv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y);
	float calm = mix(0.75, 1.0, clean);
	vec2 bend = vec2(s.x * 0.016, s.y * 0.05) * near_k * calm;
	// The smear: a few looks up and down the picture, longest where the water is seen flattest.
	float smear = mix(0.05, 0.016, clean) * (0.35 + 0.65 * near_k);
	vec3 r = vec3(0.0);
	float sum = 0.0;
	float jit = h21(floor(FRAGCOORD.xy)) - 0.5;
	for (int i = -3; i <= 3; i++) {
		float k = (float(i) + jit * 0.8) / 3.0;
		float w = 1.0 - 0.72 * abs(k);
		vec2 at = uv + bend * (1.0 + 0.5 * k) + vec2(0.0, k * smear);
		r += texture(mirror, clamp(at, vec2(0.001), vec2(0.999))).rgb * w;
		sum += w;
	}
	r /= sum;
	vec3 n = normalize(mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * vec3(-s.x * 0.12, 1.0, -s.y * 0.12));
	float ndv = clamp(dot(n, VIEW), 0.0, 1.0);
	float f = 0.03 + 0.97 * pow(1.0 - ndv, 4.0);
	// The dead river: an oily skin with paler drifts of scum on it.
	float scum = smoothstep(0.45, 0.75, vn(site.xz * vec2(0.5, 0.17) + vec2(0.0, clock * 0.03)) * 0.7 + 0.3 * vn(site.xz * vec2(1.9, 0.8)));
	vec3 skin = murk * (0.7 + 0.9 * scum);
	vec3 dead = mix(skin, r * vec3(0.8, 0.76, 0.7), clamp(f * 0.55, 0.0, 0.42) * (1.0 - 0.55 * scum));
	// A lamp still shows in it: the one blue light, drawn long.
	float cool = max(r.b - max(r.r, 0.1), 0.0);
	dead += vec3(0.12, 0.45, 1.0) * smoothstep(0.14, 0.5, cool) * 0.55;
	// The living one: dark and clear, and all sky and windows.
	vec3 alive = deep + r * mix(0.42, 0.96, clamp(f, 0.0, 1.0));
	// Lit windows keep their strength in it, over the pale walls they sit in.
	alive += vec3(1.0, 0.62, 0.26) * smoothstep(0.12, 0.5, r.r - r.b * 1.1) * windows;
	ALBEDO = mix(dead, alive, clean);
}
