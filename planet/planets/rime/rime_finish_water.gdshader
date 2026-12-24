shader_type spatial;
// [rime-finish] The film's open lake (planet/planets/rime/rime_finish_set.gd): deep blue-green water
// that mirrors the sky, the camp and the shore (mirror_tex is the same scene seen by a second
// camera from under the water line), with soft warm light far below it.
// UV.x = metres from the shore (into the lake).
render_mode diffuse_burley, specular_schlick_ggx, cull_back;

uniform sampler2D mirror_tex : source_color, filter_linear, repeat_disable;
uniform float mirror_amt = 1.0;
uniform float mirror_gain = 1.0;
uniform float glow = 0.0;
uniform float t_slow = 0.0;
uniform float calm = 0.0;  // 0 a little stirred .. 1 still
uniform vec3 deep_col : source_color = vec3(0.015, 0.21, 0.29);
uniform vec3 shoal_col : source_color = vec3(0.08, 0.48, 0.5);
uniform vec3 warm_col : source_color = vec3(1.0, 0.74, 0.38);

varying vec2 lp;

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

float swell(vec2 p) {
	return vnoise(p * 0.8 + vec2(t_slow * 0.22, t_slow * 0.1)) * 0.6 + vnoise(p * 2.3 - vec2(t_slow * 0.18, t_slow * 0.3)) * 0.28 + vnoise(p * 6.0 + vec2(-t_slow * 0.4, t_slow * 0.25)) * 0.12;
}

void vertex() {
	lp = VERTEX.xz;
}

void fragment() {
	float e = 0.12;
	float h0 = swell(lp);
	vec2 g = vec2(swell(lp + vec2(e, 0.0)) - h0, swell(lp + vec2(0.0, e)) - h0) / e;
	float dist = length(VERTEX);
	float rough = mix(1.0, 0.4, calm);
	vec3 wn = normalize(vec3(-g.x * 0.07 * rough, 1.0, -g.y * 0.07 * rough));
	vec3 vn = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	float ndv = clamp(dot(vn, VIEW), 0.0, 1.0);
	float fres = 0.08 + 0.92 * pow(1.0 - ndv, 3.2);
	// The mirror picture stands on its head: the same place across, turned over top to bottom.
	vec2 uv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y);
	vec2 off = g * rough * vec2(0.02, 0.045) * clamp(12.0 / max(dist, 1.0), 0.12, 1.0);
	uv = clamp(uv + off, vec2(0.002), vec2(0.998));
	vec3 mir = texture(mirror_tex, uv).rgb;
	float far = 0.004;
	mir = mir * 0.5 + 0.25 * texture(mirror_tex, clamp(uv + vec2(0.0, far), vec2(0.002), vec2(0.998))).rgb + 0.25 * texture(mirror_tex, clamp(uv - vec2(0.0, far), vec2(0.002), vec2(0.998))).rgb;
	float shoal = exp(-max(UV.x, 0.0) * 0.42);
	vec3 body = mix(deep_col, shoal_col, shoal * 0.8);
	body *= 0.85 + 0.3 * vnoise(lp * 0.12 + 3.0);
	float blob = smoothstep(0.5, 0.95, vnoise(lp * 0.13 + vec2(0.0, t_slow * 0.03)) * 0.65 + vnoise(lp * 0.27 + 8.0) * 0.35);
	// Light from far down: turquoise round a small warm heart.
	vec3 warm = (shoal_col * 0.55 * blob + warm_col * 0.2 * blob * blob * blob) * glow * smoothstep(1.0, 7.0, UV.x) * (0.85 + 0.3 * h0);
	float k = clamp((0.24 + 0.76 * fres) * mirror_amt, 0.0, 1.0);
	ALBEDO = vec3(0.0);
	SPECULAR = 0.2;
	ROUGHNESS = 0.12;
	NORMAL = vn;
	EMISSION = body * (1.0 - k * 0.6) + warm * (1.0 - k) + mir * k * mirror_gain;
}
