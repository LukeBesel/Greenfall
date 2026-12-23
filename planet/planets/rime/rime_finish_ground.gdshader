shader_type spatial;
// [rime-finish] The land round the film's lake (planet/planets/rime/rime_finish_set.gd). First grey
// old snow, dead and flat; as the lake wakes the snow turns clean, the water's edge goes dark and
// wet, and moss comes out of it (never a carpet: patches, thinning up the bank).
// UV.x = metres from the water's edge, UV.y = how much this is the camp's yard.
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D snow_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grit_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float wake = 0.0;   // 0 dead grey .. 1 clean snow
uniform float green = 0.0;  // metres the moss has come up the bank
uniform float wet = 0.0;    // the thawed edge
uniform vec3 dead_col : source_color = vec3(0.6, 0.62, 0.64);
uniform vec3 snow_col : source_color = vec3(0.86, 0.92, 1.0);
uniform vec3 moss_col : source_color = vec3(0.3, 0.42, 0.17);

varying vec3 lp;
varying vec3 ln;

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
	lp = VERTEX;
	ln = NORMAL;
}

void fragment() {
	vec2 p = lp.xz;
	float d = UV.x;
	float dist = length(VERTEX);
	float n = fbm(p * 0.16);
	float n2 = fbm(p * 0.9 + 5.0);
	vec3 st = mix(texture(snow_tex, p * 0.17).rgb, texture(snow_tex, p * 0.031 + 0.3).rgb, 0.5);
	vec3 dead = st * dead_col * mix(0.78, 1.0, n);
	vec3 clean = st * snow_col * 1.12;
	vec3 col = mix(dead, clean, wake);
	float rough = 0.85;
	float steep = smoothstep(0.22, 0.5, 1.0 - ln.y);
	vec3 rock = mix(vec3(0.17, 0.2, 0.25), vec3(0.3, 0.36, 0.43), n2);
	col = mix(col, rock, steep * 0.7);
	// The thawed edge: dark wet grit, then moss, with snow left lying in the hollows.
	float edge = d + (n2 - 0.5) * 2.6 + (n - 0.5) * 2.0;
	float bare = wet * (1.0 - smoothstep(0.9, 2.3, edge));
	vec3 grit = texture(grit_tex, p * 0.31).rgb * vec3(0.4, 0.43, 0.46);
	col = mix(col, grit, bare);
	rough = mix(rough, 0.35, bare * (1.0 - smoothstep(-0.2, 1.0, d)));
	float patch_n = fbm(p * 0.42 + 77.0) * 0.6 + n2 * 0.4;
	float m = smoothstep(0.47, 0.6, patch_n + 0.2 * (1.0 - smoothstep(0.0, green, d)) - 0.05) * (1.0 - smoothstep(green * 0.4, green, d + (n - 0.5) * green));
	m *= step(0.01, green) * smoothstep(0.1, 0.8, d) * (1.0 - steep);
	vec3 moss = mix(texture(moss_tex, p * 0.27).rgb, texture(moss_tex, p * 0.9).rgb, 0.5);
	moss = mix(vec3(dot(moss, vec3(0.3, 0.6, 0.1))), moss, 0.5) * moss_col * vec3(0.95, 0.85, 1.0);
	moss *= mix(vec3(1.0), vec3(1.35, 0.95, 0.75), smoothstep(0.5, 0.75, fbm(p * 0.45 + 31.0)) * 0.7) * (0.55 + 0.9 * vnoise(p * 5.0));
	col = mix(col, moss, m * 0.92);
	vec3 tn = texture(snow_nrm, p * 0.17).rgb * 2.0 - 1.0;
	float nk = 0.6 * (1.0 - smoothstep(30.0, 130.0, dist));
	vec3 wn = normalize(ln + vec3(tn.x, 0.0, -tn.y) * nk);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = mix(0.25, 0.5, bare);
}
