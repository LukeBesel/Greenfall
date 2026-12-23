shader_type spatial;
// [rime-finish] The film's lake ice (planet/planets/rime/rime_finish_set.gd): one mesh of plates that
// lie close enough to be one sheet. First grey snow over dead ice; then the snow draws back and the
// ice is clear and blue; cracks run along the plates' edges; then every plate drifts off on its own.
// COLOR.r = 0 middle .. 1 rim, COLOR.g = 1 on the broken side, UV = metres (this wedge's depth, height
// 0..1 down the side), UV2 = where it lay, CUSTOM0 = plate middle xz, drift xz,
// CUSTOM1 = turn (rad), size left at the end (0 = melts), delay 0..1, own number.
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform sampler2D snow_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float clear = 0.0;   // 0 snow .. 1 bare blue ice
uniform float front = 0.0;   // metres the cracks have run
uniform float open = 0.0;    // 0 whole .. 1 drifted apart
uniform float glow = 0.0;    // warm light from below
uniform float t_slow = 0.0;
uniform vec2 crack_from = vec2(2.0, 20.0);
uniform vec3 dead_col : source_color = vec3(0.6, 0.62, 0.64);
uniform vec3 ice_lo : source_color = vec3(0.02, 0.23, 0.34);
uniform vec3 ice_hi : source_color = vec3(0.2, 0.56, 0.68);
uniform vec3 warm_col : source_color = vec3(1.0, 0.74, 0.38);

varying vec2 rest;
varying float gone;
varying float own;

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

float fbm(vec2 p) {
	return vnoise(p) * 0.5 + vnoise(p * 2.03 + 17.3) * 0.28 + vnoise(p * 4.1 + 3.1) * 0.15 + vnoise(p * 8.3 + 7.7) * 0.07;
}

void vertex() {
	rest = UV2;
	own = CUSTOM1.w;
	float k = clamp(open * 1.7 - CUSTOM1.z * 0.7, 0.0, 1.0);
	k = k * k * (3.0 - 2.0 * k);
	gone = k;
	float a = CUSTOM1.x * k;
	vec2 q = VERTEX.xz - CUSTOM0.xy;
	q = vec2(q.x * cos(a) - q.y * sin(a), q.x * sin(a) + q.y * cos(a)) * mix(1.0, max(CUSTOM1.y, 0.25), k);
	VERTEX.xz = CUSTOM0.xy + q + CUSTOM0.zw * k;
	float bob = sin(t_slow * 0.9 + own * 40.0) * 0.018 * k;
	VERTEX.y += bob + q.x * sin(t_slow * 0.7 + own * 23.0) * 0.006 * k;
	// A plate that melts goes down into the water for good.
	VERTEX.y -= (1.0 - step(0.01, CUSTOM1.y)) * smoothstep(0.45, 1.0, k) * 0.75;
}

void fragment() {
	vec2 p = rest;
	float side = step(0.5, COLOR.g);
	float dist = length(VERTEX);
	float n = fbm(p * 0.14 + 3.0);
	float n2 = fbm(p * 0.7);
	// Snow on top: it goes from the crack outward, and lies on in thin wind-drawn streaks.
	vec3 st = mix(texture(snow_tex, p * 0.15).rgb, texture(snow_tex, p * 0.033 + 0.3).rgb, 0.5);
	float far = clamp(length(p - crack_from) / 60.0, 0.0, 1.0);
	float cover = smoothstep(-0.14, 0.14, n * 0.9 + far * 0.5 - clear * 1.45 + 0.1);
	float streak = smoothstep(0.62, 0.86, fbm(vec2(p.x * 0.12 + p.y * 0.05, p.y * 0.7 - p.x * 0.2) + 9.0)) * 0.5;
	float snow = max(cover, streak * (1.0 - 0.45 * clear));
	vec3 snow_c = st * mix(dead_col * mix(0.8, 1.0, n), vec3(0.84, 0.92, 1.0), clear);
	// Clear ice: deep where the water under it is deep, with long pale faults and trapped air.
	float deep = smoothstep(0.25, 0.75, fbm(p * 0.09 + 21.0));
	vec3 ice = mix(ice_hi, ice_lo, 0.45 + 0.5 * deep);
	float w1 = abs(fbm(p * 0.13 + 40.0) - 0.5);
	float w2 = abs(fbm(p * 0.33 + 11.0) - 0.48);
	float aa = fwidth(p.x) + fwidth(p.y);
	float fault = (1.0 - smoothstep(0.0, 0.007 + aa * 0.05, w1)) * 0.6 + (1.0 - smoothstep(0.0, 0.008 + aa * 0.1, w2)) * 0.35;
	ice = mix(ice, vec3(0.55, 0.8, 0.9), fault * 0.7);
	vec2 bc = floor(p * 5.0);
	float bub = step(0.82, h21(bc)) * (1.0 - smoothstep(0.12, 0.3, length(fract(p * 5.0) - 0.5))) * smoothstep(0.5, 0.7, n2);
	ice = mix(ice, vec3(0.6, 0.82, 0.9), bub * 0.5 * (1.0 - smoothstep(9.0, 26.0, dist)));
	vec3 col = mix(ice, snow_c, snow);
	// Warm light under the ice, before it opens and while it does.
	float blob = smoothstep(0.5, 0.78, fbm(p * 0.13 + vec2(0.0, t_slow * 0.02)));
	vec3 em = (ice_hi * 0.45 * blob + warm_col * 0.16 * blob * blob * blob) * glow * (1.0 - snow) * (1.0 - fault);
	em += ice * 0.2 * (1.0 - snow) * clear;
	// The crack: it comes along the plates' edges, first the long one, then what leaves it.
	float to_edge = (1.0 - COLOR.r) * UV.x;
	float line_x = crack_from.x + sin(p.y * 0.21) * 2.2;
	float at = (crack_from.y - p.y) * 0.8 + abs(p.x - line_x) * 2.1 + (own - 0.5) * 5.0;
	float ran = 1.0 - smoothstep(front - 1.5, front, at);
	ran *= step(0.01, front);
	// The first, long crack is the widest; what leaves it is thinner and stops here and there.
	float first = 1.0 - smoothstep(1.2, 5.0, abs(p.x - line_x));
	float some = max(first, smoothstep(0.36, 0.52, fbm(p * 0.23 + 60.0)));
	some = max(some, smoothstep(0.02, 0.1, open));
	float wide = mix(0.012, 0.04, first) * smoothstep(0.0, 7.0, front - at) + min(fwidth(to_edge), 0.12) * 0.7;
	float hair = 1.0 - smoothstep(wide * 0.4, wide, to_edge);
	float fr_n = vnoise(p * 6.0) * 0.6 + vnoise(p * 17.0) * 0.4;
	float frost = pow(1.0 - smoothstep(wide * 0.6, wide + 0.05 + 0.2 * fr_n, to_edge), 1.7) * (1.0 - hair) * fr_n;
	ran *= some;
	col = mix(col, vec3(0.7, 0.87, 0.93), frost * ran * 0.6 * (1.0 - side) * (1.0 - 0.5 * gone));
	col = mix(col, vec3(0.008, 0.09, 0.13), hair * ran * (1.0 - side) * (1.0 - gone));
	// The broken side: blue-green glass, lit through.
	vec3 wall = mix(vec3(0.5, 0.82, 0.88), vec3(0.03, 0.26, 0.34), smoothstep(0.0, 0.9, UV.y));
	col = mix(col, wall, side);
	em = mix(em, wall * 0.1 + warm_col * glow * 0.05, side);
	NORMAL = normalize((VIEW_MATRIX * vec4(mix(vec3(0.0, 1.0, 0.0), normalize(mat3(INV_VIEW_MATRIX) * NORMAL), side), 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = mix(mix(0.12 + 0.2 * fault, 0.85, snow), 0.3, side);
	SPECULAR = mix(0.55, 0.2, snow);
	EMISSION = em;
}
