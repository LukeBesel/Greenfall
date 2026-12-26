shader_type spatial;
// [rime-finish] The open water that stays in Rime's ice after its 100% film
// (planet/planets/rime/rime_finish.gd): a long thawed pool. A ribbon laid along it, UV = (metres
// across, metres along), UV2.x = half width of open water here, UV2.y = how far this vertex rises
// from its ground to the water's level. From the middle out: deep blue-green water with soft warm
// light far down and the aurora mirrored in it, a turquoise shoal, a dark wet edge, moss that thins
// out into the snow.
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx, shadows_disabled;

uniform float glow = 0.0;
uniform float glow_gain = 0.26;
uniform float t_slow = 0.0;
uniform float aurora = 0.0;  // how much of the curtains is up there to be mirrored
uniform vec3 up_world = vec3(0.0, 1.0, 0.0);
uniform vec3 along_world = vec3(0.0, 0.0, 1.0);
uniform vec3 deep_col : source_color = vec3(0.006, 0.09, 0.135);
uniform vec3 shoal_col : source_color = vec3(0.05, 0.33, 0.36);
uniform vec3 wet_col : source_color = vec3(0.16, 0.17, 0.17);
uniform vec3 moss_col : source_color = vec3(0.2, 0.29, 0.12);
uniform vec3 ice_col : source_color = vec3(0.62, 0.8, 0.88);
uniform vec3 warm_col : source_color = vec3(1.0, 0.6, 0.27);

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
	return vnoise(p) * 0.55 + vnoise(p * 2.1 + 17.3) * 0.3 + vnoise(p * 4.3 + 3.1) * 0.15;
}

float swell(vec2 p) {
	return vnoise(p * 0.9 + vec2(t_slow * 0.2, t_slow * 0.1)) * 0.6 + vnoise(p * 2.7 - vec2(t_slow * 0.17, t_slow * 0.26)) * 0.4;
}

void vertex() {
	VERTEX.y += UV2.y;
}

void fragment() {
	vec2 p = UV;
	float side = p.x < 0.0 ? 17.0 : 0.0;
	// A soft shore: bays and points, no saw teeth.
	float ww = UV2.x * (0.82 + 0.5 * vnoise(vec2(p.y * 0.34 + side, 1.5)) + 0.14 * vnoise(vec2(p.y * 1.3 + side, 7.0)));
	float d = abs(p.x) - ww;  // metres from the water's edge, less than 0 = water
	float have = smoothstep(0.02, 0.3, UV2.x);
	float aa = fwidth(d) + 0.01;
	float n = fbm(p * 1.1 + side);
	float k_water = (1.0 - smoothstep(-aa, aa, d)) * have;
	float shoal = exp(min(d, 0.0) * 1.5);
	// --- Water
	float e = 0.1;
	float h0 = swell(p);
	vec2 g = vec2(swell(p + vec2(e, 0.0)) - h0, swell(p + vec2(0.0, e)) - h0) / e;
	vec3 upv = normalize((VIEW_MATRIX * vec4(up_world, 0.0)).xyz);
	vec3 alv = normalize((VIEW_MATRIX * vec4(along_world, 0.0)).xyz);
	vec3 acv = cross(upv, alv);
	vec3 wn = normalize(upv - (acv * g.x + alv * g.y) * 0.06);
	float ndv = clamp(dot(wn, VIEW), 0.0, 1.0);
	float fres = 0.1 + 0.9 * pow(1.0 - ndv, 3.0);
	vec3 r = reflect(-VIEW, wn);
	float el = dot(r, upv);
	float az = atan(dot(r, acv), dot(r, alv));
	float hem = 0.24 + 0.05 * sin(az * 3.0 + t_slow * 0.02) + 0.05 * vnoise(vec2(az * 4.0, 2.0));
	float over = el - hem;
	float rays = 0.45 + 0.55 * vnoise(vec2(az * 26.0 + t_slow * 0.03, 4.0));
	float cur = smoothstep(-0.03, 0.04, over) * exp(-max(over, 0.0) * 4.0) * rays;
	vec3 mir = mix(vec3(0.1, 0.72, 0.42), vec3(0.3, 0.22, 0.75), smoothstep(0.05, 0.4, over)) * cur * aurora;
	vec3 body = mix(deep_col, shoal_col, shoal) * (0.88 + 0.24 * vnoise(p * 0.5));
	float blob = smoothstep(0.3, 0.8, vnoise(vec2(p.x * 0.45, p.y * 0.22 - t_slow * 0.03)) * 0.7 + vnoise(p * 0.9 + 4.0) * 0.3);
	vec3 warm = warm_col * glow * glow_gain * blob * (1.0 - shoal);
	// A few thin leaves of old ice near the edge.
	float leaf = smoothstep(0.66, 0.7, fbm(p * vec2(0.9, 0.7) + 31.0)) * smoothstep(-1.4, -0.5, d) * (1.0 - smoothstep(-0.22, -0.12, d));
	// --- The bank
	float wet = 1.0 - smoothstep(0.12, 0.5 + 0.4 * n, d);
	float moss = (1.0 - smoothstep(0.6, 1.9, d + (n - 0.5) * 2.2)) * smoothstep(0.3, 0.52, fbm(p * 2.3 + 5.0) + 0.12);
	vec3 bank = mix(moss_col * (0.6 + 0.9 * fbm(p * 7.0)), wet_col * (0.6 + 0.8 * vnoise(p * 11.0)), wet);
	vec3 col = mix(bank, body, k_water);
	col = mix(col, ice_col, leaf * k_water * 0.75);
	ALBEDO = col;
	NORMAL = normalize(mix(upv, wn, k_water));
	ROUGHNESS = mix(0.8 - 0.4 * wet, mix(0.07, 0.5, leaf), k_water);
	SPECULAR = mix(0.3, 0.5, k_water);
	EMISSION = k_water * (1.0 - leaf) * (body * 0.16 + warm * (1.0 - fres) + mir * (0.25 + 0.75 * fres));
	ALPHA = max(k_water, max(wet, moss * 0.92) * have * (1.0 - smoothstep(1.7, 2.3, d)));
}
