shader_type spatial;
// [rime outskirts] Rock and glacier ice standing out of Rime's snow (rime_land.gd), drawn in batches.
// Everything is taken in the instance's own frame in metres, so "up" is right all round the moon.
//   COLOR.r  1 where snow always lies (the drift at the foot)   COLOR.g  shade in the hollows
//   INSTANCE_CUSTOM.r  0 to 1: how much of the ground round it is clean. Rock: the snow draws back
//   and lichen shows. Ice: it clears and lets more light through.
//   INSTANCE_CUSTOM.g  1 on a frozen lake: its snow is never sooty.
render_mode diffuse_burley, specular_schlick_ggx;

uniform float ice = 0.0;           // 0 rock, 1 glacier ice
uniform float heap = 0.0;          // 1: nothing but snow (the drifts against the old works)
uniform float bands = 0.75;        // layers a metre (old snowfalls in the ice, beds in the rock)
uniform vec3 rock_tint : source_color = vec3(0.62, 0.66, 0.74);
uniform vec3 ice_deep : source_color = vec3(0.13, 0.31, 0.44);
uniform vec3 ice_pale : source_color = vec3(0.6, 0.74, 0.82);
uniform vec3 snow_tint : source_color = vec3(0.86, 0.92, 0.98);
uniform vec3 soot_tint : source_color = vec3(0.36, 0.35, 0.36);
uniform vec3 clean_tint : source_color = vec3(0.74, 0.77, 0.77);
uniform sampler2D rock_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 opos;
varying vec3 onrm;
varying float warm;
varying float sooty;
varying float away;
varying mat3 to_view;

float h31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float vn3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	vec3 sc = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	opos = VERTEX * sc;
	onrm = normalize(NORMAL / sc);
	warm = INSTANCE_CUSTOM.r;
	sooty = 1.0 - INSTANCE_CUSTOM.g;
	away = fract(dot(MODEL_MATRIX[3].xyz, vec3(0.137, 0.071, 0.193))) * 17.0;
	to_view = mat3(MODELVIEW_MATRIX[0].xyz / sc.x, MODELVIEW_MATRIX[1].xyz / sc.y, MODELVIEW_MATRIX[2].xyz / sc.z);
}

vec4 tri(sampler2D t, vec3 p, vec3 w) {
	return texture(t, p.zy) * w.x + texture(t, p.xz) * w.y + texture(t, p.xy) * w.z;
}

vec3 tri_n(sampler2D t, vec3 p, vec3 w, vec3 n, float amount) {
	vec3 a = texture(t, p.zy).xyz * 2.0 - 1.0;
	vec3 b = texture(t, p.xz).xyz * 2.0 - 1.0;
	vec3 c = texture(t, p.xy).xyz * 2.0 - 1.0;
	return normalize(n + amount * (vec3(0.0, a.y, a.x) * w.x + vec3(b.x, 0.0, b.y) * w.y + vec3(c.x, c.y, 0.0) * w.z));
}

void fragment() {
	vec3 n = normalize(onrm);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 q = opos + away;
	float broad = vn3(q * 0.31);
	float mid = vn3(q * 1.7);
	float bed = opos.y * bands + broad * 1.1 + dot(opos.xz, vec2(0.05, 0.03));
	float px = fwidth(bed);
	vec3 col;
	vec3 nn;
	float rough;
	vec3 emit = vec3(0.0);
	if (ice > 0.5) {
		// Old snowfalls pressed into layers: pale bubbly ice between clear blue, a thin dirty line now and then.
		float layer = vn3(vec3(bed * 2.3, q.xz * 0.08));
		float line = smoothstep(0.72, 0.86, vn3(vec3(bed * 6.0, q.zx * 0.11))) * (1.0 - smoothstep(0.1, 0.4, px));
		float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		float graze = pow(1.0 - face, 2.5);
		float seam = abs(fract(dot(q, vec3(0.23, 0.05, 0.19)) + mid * 0.3) - 0.5);
		float sw = max(0.006, fwidth(dot(q, vec3(0.23, 0.05, 0.19))));
		float crack = (1.0 - smoothstep(0.0, sw, seam)) * (0.006 / sw) * smoothstep(0.4, 0.7, broad);
		col = mix(ice_deep, ice_pale, clamp(0.22 + 0.62 * layer + 0.25 * (mid - 0.5) + 0.35 * graze, 0.0, 1.0));
		col = mix(col, vec3(0.2, 0.26, 0.31), line * 0.4);
		col = mix(col, vec3(0.86, 0.94, 1.0), crack * 0.6);
		// Each step is frosted white towards its top and blue in the hollow at its foot, with faint
		// upright runs where water froze on the way down; the grain is the stone's own, very faint.
		float run = vn3(vec3(q.x * 2.6, opos.y * 0.22, q.z * 2.6));
		float grain = dot(tri(rock_alb, q * 0.13, w).rgb, vec3(0.33));
		float frosted = smoothstep(0.58, 1.02, COLOR.g + (broad - 0.5) * 0.5 + (run - 0.5) * 0.22);
		col = mix(col, vec3(0.6, 0.72, 0.81), frosted * 0.6 * (1.0 - 0.45 * warm));
		col *= mix(0.92, 1.06, warm) * (0.62 + 1.6 * grain);
		nn = tri_n(rock_nrm, q * 0.16, w, n, 0.35);
		rough = mix(0.36, 0.2, warm) + 0.25 * layer;
		emit = ice_deep * (0.05 + 0.05 * warm) * (1.0 - graze);
	} else {
		vec3 t = tri(rock_alb, q * 0.23, w).rgb;
		vec3 t2 = tri(rock_alb, q.yzx * 0.061, w).rgb;
		float g = dot(t, vec3(0.3, 0.55, 0.15));
		col = mix(vec3(g), t, 0.22) * (0.65 + 2.6 * dot(t2, vec3(0.33))) * rock_tint * 1.5;
		// Beds: some darker, with a thin shadow where one ends.
		float b = vn3(vec3(floor(bed), away, 2.0));
		float joint = 1.0 - smoothstep(0.03, 0.09 + px, min(fract(bed), 1.0 - fract(bed)));
		col *= mix(0.78, 1.16, b) * (1.0 - 0.3 * joint * smoothstep(0.35, 0.65, mid) * (1.0 - smoothstep(0.1, 0.5, px)));
		nn = tri_n(rock_nrm, q * 0.23, w, n, 1.1);
		rough = 0.86;
		// Lichen, once it is warm enough: a fine crust on the brighter grain of the stone, thickest
		// where snow lay on the ledges.
		float crust = smoothstep(0.3, 0.75, broad * 0.6 + mid * 0.4) * smoothstep(-0.05, 0.5, n.y + 0.25);
		float colony = crust * smoothstep(0.1, 0.2, g + (vn3(q * 14.0) - 0.5) * 0.12);
		vec3 green = mix(vec3(0.17, 0.2, 0.08), vec3(0.3, 0.25, 0.1), smoothstep(0.3, 0.7, vn3(q * 0.9 + 3.0)));
		col = mix(col, green, colony * warm * 0.7);
	}
	// Snow on whatever is flat enough to hold it, its edge broken by the stone under it.
	vec4 st = tri(snow_alb, q * 0.45, w);
	float hold = n.y + (mid - 0.5) * 0.34 + (nn.y - n.y) * 0.4 - 0.2 * warm * (1.0 - COLOR.r);
	float snow = max(smoothstep(0.42, 0.58, hold), smoothstep(0.35, 0.65, COLOR.r + (mid - 0.5) * 0.5));
	snow = max(snow, heap);
	// A dusting blown into the rough of steeper faces.
	snow = max(snow, 0.6 * smoothstep(0.52, 0.8, mid * 0.6 + broad * 0.5) * smoothstep(0.02, 0.4, n.y) * (1.0 - 0.7 * warm));
	// The foot of the drift takes the colour of the ground round it: grey with soot and grit where nobody
	// has cleaned, the soft grey of trodden snow where someone has. On a lake it stays white.
	float low = sooty * (1.0 - smoothstep(0.1, 1.5, opos.y + (mid - 0.5) * 0.9 + (broad - 0.5) * 0.7));
	float tex = dot(st.rgb, vec3(0.33));
	vec3 white = mix(st.rgb, vec3(0.78), 0.45) * snow_tint * mix(0.82, 0.93, warm);
	vec3 foot = mix(tex * soot_tint, mix(tex, 0.78, 0.6) * clean_tint, warm);
	col = mix(col, mix(white, foot, low * 0.9), snow);
	nn = normalize(mix(nn, tri_n(snow_nrm, q * 0.45, w, n, 0.5), snow));
	float shade = mix(1.0, COLOR.g, 0.8 * (1.0 - 0.6 * heap));
	ALBEDO = col * shade;
	NORMAL = normalize(to_view * nn);
	ROUGHNESS = mix(rough, 0.88, snow);
	SPECULAR = mix(0.4, 0.3, snow);
	EMISSION = emit * (1.0 - snow) * shade;
	AO = shade;
}
