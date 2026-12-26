shader_type spatial;
// [planet-anvil] Anvil terrain beyond the field (env.gd builds the heightfield), the core pit's
// benches and the slag heaps. Any texture is recoloured to the planet palette from its luminance:
// iron-oxide dust on the flats, layered sediment strata with dark desert-varnish streaks on mesa
// walls and pit risers. Restoring spreads crusty lichen first, then red-leaf groundcover, then
// green in the hollows; slag = 1 makes it dark glassy foundry slag (which greens over too).
// Every texture on a slope, its relief included, is laid on from the side it faces: laid on from above it
// ran down the quarry walls in streaks.
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D tex_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_a : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_b : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_b : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;  // bare rock
uniform sampler2D nrm_c : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_d : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;  // burst crust on slag
uniform sampler2D tex_g : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 dust_col = vec3(0.78, 0.4, 0.24);
uniform vec3 rock_col = vec3(0.52, 0.27, 0.17);
uniform vec3 band_col = vec3(0.86, 0.56, 0.38);
uniform vec3 lichen_col = vec3(0.44, 0.54, 0.3);
uniform vec3 redleaf_col = vec3(0.62, 0.12, 0.1);
uniform vec3 green_col = vec3(0.3, 0.52, 0.2);
uniform float scale_a = 0.14;
uniform float scale_b = 0.3;   // grit and stones, seen from Lumi's height
uniform float scale_c = 0.2;   // the rock face
uniform float restore = 0.0;
uniform float slag = 0.0;
uniform float strata = 1.0;
uniform float ripple = 0.6;
uniform vec3 ember_col = vec3(1.0, 0.32, 0.08);
uniform float ember = 0.0;      // glowing cracks in slag (fades as restored)
// [anvil-look] A site on the globe stands at any tilt, so its ground is worked out in the site's
// own frame (the kit sets site_inv: world to site, +Y up). Identity = world space (the flat field).
uniform mat4 site_inv = mat4(1.0);
// A works' own ground (site_zone 1): soot and clinker round the works out to about works_r, the
// rust plain beyond, pale ash combed into drifts by the wind. Cleaning lifts the soot.
uniform float site_zone = 0.0;
uniform float works_r = 30.0;
uniform vec2 site_shift = vec2(0.0);   // per site: moves the noise so no two yards match
uniform vec3 soot_col = vec3(0.06, 0.05, 0.045);
uniform vec3 ash_col = vec3(0.6, 0.56, 0.52);
// The planet's ground past the site's rim (rim_r > 0): the disc eases into it.
uniform float rim_r = 0.0;
uniform vec3 rim_col = vec3(0.3, 0.15, 0.1);

varying vec3 wpos;   // site frame (world when site_inv is identity)
varying vec3 wnrm;
varying float cam_d;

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

// The noise is made in square cells. Turned askew, and each finer layer askew to the one before, the cells
// do not show: laid square to the yard they gave the ash and the rust edges straight as a box.
const mat2 SKEW2 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
const mat3 SKEW3 = mat3(vec3(0.48, 0.64, -0.6), vec3(-0.8, 0.6, 0.0), vec3(0.36, 0.48, 0.8));

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		p = SKEW2 * p;
		v += a * vnoise(p);
		p = p * 2.03 + 17.3;
		a *= 0.5;
	}
	return v;
}

// The same without its finest layer, where nobody can see that.
float fbm3(vec2 p) {
	float v = 0.03;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		p = SKEW2 * p;
		v += a * vnoise(p);
		p = p * 2.03 + 17.3;
		a *= 0.5;
	}
	return v;
}

// All colour here is mixed as it is seen (sRGB). The desktop renderer hands pictures over linear and wants
// linear back; the compatibility one works in sRGB throughout.
vec3 seen(vec3 c, bool srgb) {
	return srgb ? c : pow(max(c, vec3(0.0)), vec3(1.0 / 2.2));
}

float lum(vec3 c, bool srgb) {
	float l = dot(c, vec3(0.3, 0.55, 0.15));
	return srgb ? l : pow(max(l, 0.0), 1.0 / 2.2);
}

vec3 two_scale(sampler2D t, vec2 p, float s) {
	vec3 a = texture(t, p * s).rgb;
	vec3 b = texture(t, p * s * 0.21 + vec2(0.37, 0.71)).rgb;
	return mix(a, b, 0.4);
}

float h31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1137, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

vec3 h33(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

float vnoise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 a = vec4(h31(i), h31(i + vec3(1, 0, 0)), h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)));
	vec4 b = vec4(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)));
	vec4 m = mix(a, b, f.z);
	return mix(mix(m.x, m.y, f.x), mix(m.z, m.w, f.x), f.y);
}

// One texture from the three sides, the sides that hardly count left out: its brightness in w, its relief
// (which way the surface leans, site frame) in xyz.
vec4 sides(sampler2D t, sampler2D tn, vec3 q, vec3 qx, vec3 qy, vec3 w, float s, bool srgb) {
	vec4 o = vec4(0.0);
	q *= s;
	qx *= s;
	qy *= s;
	if (w.y > 0.0) {
		vec2 k = textureGrad(tn, q.xz, qx.xz, qy.xz).rg * 2.0 - 1.0;
		o += w.y * vec4(k.x, 0.0, -k.y, lum(textureGrad(t, q.xz, qx.xz, qy.xz).rgb, srgb));
	}
	const vec2 up = vec2(1.0, -1.0);
	if (w.x > 0.0) {
		vec2 k = textureGrad(tn, q.zy * up, qx.zy * up, qy.zy * up).rg * 2.0 - 1.0;
		o += w.x * vec4(0.0, k.y, k.x, lum(textureGrad(t, q.zy * up, qx.zy * up, qy.zy * up).rgb, srgb));
	}
	if (w.z > 0.0) {
		vec2 k = textureGrad(tn, q.xy * up, qx.xy * up, qy.xy * up).rg * 2.0 - 1.0;
		o += w.z * vec4(k.x, k.y, 0.0, lum(textureGrad(t, q.xy * up, qx.xy * up, qy.xy * up).rgb, srgb));
	}
	return o;
}

// The same for a texture's brightness alone.
float bright(sampler2D t, vec3 q, vec3 qx, vec3 qy, vec3 w, float s, bool srgb) {
	float o = 0.0;
	q *= s;
	qx *= s;
	qy *= s;
	const vec2 up = vec2(1.0, -1.0);
	if (w.y > 0.0) {
		o += w.y * lum(textureGrad(t, q.xz, qx.xz, qy.xz).rgb, srgb);
	}
	if (w.x > 0.0) {
		o += w.x * lum(textureGrad(t, q.zy * up, qx.zy * up, qy.zy * up).rgb, srgb);
	}
	if (w.z > 0.0) {
		o += w.z * lum(textureGrad(t, q.xy * up, qx.xy * up, qy.xy * up).rgb, srgb);
	}
	return o;
}

// The same for a surface's relief alone.
vec3 relief(sampler2D tn, vec3 q, vec3 qx, vec3 qy, vec3 w, float s) {
	vec3 o = vec3(0.0);
	q *= s;
	qx *= s;
	qy *= s;
	if (w.y > 0.0) {
		vec2 k = textureGrad(tn, q.xz, qx.xz, qy.xz).rg * 2.0 - 1.0;
		o += w.y * vec3(k.x, 0.0, -k.y);
	}
	const vec2 up = vec2(1.0, -1.0);
	if (w.x > 0.0) {
		vec2 k = textureGrad(tn, q.zy * up, qx.zy * up, qy.zy * up).rg * 2.0 - 1.0;
		o += w.x * vec3(0.0, k.y, k.x);
	}
	if (w.z > 0.0) {
		vec2 k = textureGrad(tn, q.xy * up, qx.xy * up, qy.xy * up).rg * 2.0 - 1.0;
		o += w.z * vec3(k.x, k.y, 0.0);
	}
	return o;
}

// Three noises for the price of one.
vec3 vnoise33(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h33(i), h33(i + vec3(1, 0, 0)), f.x), mix(h33(i + vec3(0, 1, 0)), h33(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h33(i + vec3(0, 0, 1)), h33(i + vec3(1, 0, 1)), f.x), mix(h33(i + vec3(0, 1, 1)), h33(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// The crust's plates: how far to the nearest crack (0 on it), and which way leads away from it.
vec4 plates(vec3 q) {
	vec3 c = floor(q - 0.5);
	float d1 = 9.0;
	float d2 = 9.0;
	vec3 a = vec3(0.0);
	vec3 b = vec3(0.0);
	for (int k = 0; k < 8; k++) {
		vec3 g = c + vec3(float(k & 1), float((k >> 1) & 1), float(k >> 2));
		vec3 v = g + 0.5 + (h33(g) - 0.5) * 0.62 - q;
		float d = dot(v, v);
		if (d < d1) {
			d2 = d1;
			b = a;
			d1 = d;
			a = v;
		} else if (d < d2) {
			d2 = d;
			b = v;
		}
	}
	vec3 e = b - a;
	float l = max(length(e), 1e-3);
	return vec4(-e / l, (d2 - d1) * 0.5 / l);
}

void vertex() {
	wpos = (site_inv * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((site_inv * MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	cam_d = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	if (IN_SHADOW_PASS) {
		// What casts the shadow lies a little inside the ground: a wall is made of flat faces, and where the sun
		// grazed it, whole faces stood in their own shadow, straight edged, beside lit ones.
		VERTEX -= NORMAL * mix(0.3, 1.0, slag) / max(length(MODEL_MATRIX[0].xyz), 0.01);
	}
}

void fragment() {
	vec2 site_p = wpos.xz;
	vec2 p = site_p + site_shift;
	vec3 n = normalize(wnrm);
	float slope = 1.0 - clamp(n.y, 0.0, 1.0);
	float n1 = fbm3(p * 0.011);
	float n2 = fbm(p * 0.06 + 11.0);
	vec3 q = vec3(p.x, wpos.y, p.y);
	vec3 qs = SKEW3 * q;
	vec3 qt = SKEW3 * qs;
	float n3 = vnoise3(qs * 0.3) * 0.5 + vnoise3(qt * 0.83 + 7.1) * 0.3 + vnoise3(SKEW3 * qt * 2.3 + 3.7) * 0.2;
	float dist = cam_d;
	vec3 qx = dFdx(q);
	vec3 qy = dFdy(q);
	// How steep, by the face as it truly lies: at a sharp edge the soft normal leans half way over, and a wall
	// would take its texture from above. Which way round, by the soft normal: the faces' own way changes in
	// steps, and each step stood on the wall as a straight upright line.
	vec3 face_n = normalize(cross(qx, qy) + n * 1e-9);
	float round_l = length(n.xz);
	if (round_l > 0.05) {
		face_n.xz = n.xz * (length(face_n.xz) / round_l);
	}
	vec3 tw = pow(abs(face_n), vec3(6.0));
	tw /= (tw.x + tw.y + tw.z);
	tw = max(tw - 0.06, 0.0);  // a side that hardly counts is not worth its textures
	tw /= (tw.x + tw.y + tw.z);
	bool all_slag = slag > 0.999;
	float near_k = 1.0 - smoothstep(14.0, 45.0, dist);
	vec4 grit = sides(tex_b, nrm_b, q, qx, qy, tw, scale_b, OUTPUT_IS_SRGB);
	// Dust: the texture's detail, recoloured.
	float la = min(grit.w * 2.0, 0.75);
	if (!all_slag) {
		la = mix(lum(two_scale(tex_a, p, scale_a), OUTPUT_IS_SRGB), la, 0.65);
	}
	vec3 dust = dust_col * la * 1.9 * mix(0.86, 1.1, n2);
	// Not one red all over: beds of dark basalt grit and paler clay show through, their edges broken up by the stones.
	float bare = n2 * 0.6 + n3 * 0.4 + (grit.w - 0.11) * 0.25;
	dust = mix(dust, vec3(0.13, 0.1, 0.09) * la * 2.2, smoothstep(0.5, 0.62, bare) * 0.7);
	dust = mix(dust, mix(dust_col, vec3(0.62, 0.42, 0.28), 0.65) * la * 1.7, smoothstep(0.45, 0.36, bare) * 0.5);
	// Rock: slabs, with the same rock four times finer over them near the eye.
	vec4 face = vec4(0.0, 0.0, 0.0, 0.36);
	if (slope > 0.08 || slag > 0.001) {
		face = sides(tex_c, nrm_c, q, qx, qy, tw, scale_c, OUTPUT_IS_SRGB);
		if (near_k > 0.01) {
			vec4 close = sides(tex_c, nrm_c, q + 0.37, qx, qy, tw, scale_c * 4.3, OUTPUT_IS_SRGB);
			face = vec4(face.xyz * 2.2 + close.xyz * 1.3 * near_k, face.w * mix(1.0, clamp(close.w * 2.8, 0.4, 1.8), 0.6 * near_k));
		} else {
			face.xyz *= 2.2;
		}
	}
	float lb = clamp((face.w - 0.36) * 2.4 + 0.45, 0.08, 1.1);
	float by = wpos.y + (fbm3(p * 0.018) - 0.5) * 9.0;
	vec3 rock = rock_col * lb * 1.9;
	if (strata > 0.0) {
		float layer = smoothstep(0.3, 0.75, fbm(vec2(by * 0.21, n1 * 2.0)));
		float fine = sin(by * 2.3 + n3 * 2.0) * 0.5 + 0.5;
		rock = mix(rock_col, band_col, layer * strata) * lb * 1.9 * mix(0.9, 1.05, fine * strata);
		float varnish = smoothstep(0.55, 0.85, vnoise3(vec3(q.x * 0.55, q.y * 0.09, q.z * 0.55)));
		rock *= mix(1.0, 0.68, varnish * strata * slope);
	}
	float mb = smoothstep(0.3, 0.55, slope + (n2 - 0.5) * 0.16 + (lb - 0.45) * 0.22);
	vec3 alb = mix(dust, rock, mb);
	float rough = mix(0.95, 0.88, mb);
	float spec = 0.35;
	// Wind-scoured streaks and faint ripples on the flats.
	vec2 ws = vec2(dot(p, vec2(0.83, 0.56)), dot(p, vec2(-0.56, 0.83)));
	float st = 0.5;
	if (!all_slag) {
		st = fbm(vec2(ws.x * 0.01, ws.y * 0.045) + 5.0);
		alb *= mix(0.88, 1.08, smoothstep(0.3, 0.7, st) * (1.0 - mb));
		float ph = ws.x * 2.0 + fbm(p * 0.09) * 9.0;
		float rk = ripple * (1.0 - mb) * (1.0 - smoothstep(30.0, 140.0, dist));
		alb *= 1.0 + sin(ph) * 0.04 * rk;
	}
	if (site_zone > 0.001 && slag < 0.999) {
		float zr = length(site_p);
		float flat_k = (1.0 - mb) * site_zone * (1.0 - slag);
		// Soot and clinker: thick round the works, in spills and tongues beyond, thinning as the
		// base is cleaned (the rain and the brooms get most of it; some stays in the hollows).
		float reach = zr + (n2 - 0.5) * 26.0 + (n1 - 0.5) * 18.0;
		float sootk = 1.0 - smoothstep(works_r * 0.45, works_r * 1.15, reach);
		sootk = max(sootk, smoothstep(0.6, 0.78, n2 * 0.55 + n1 * 0.45 + n3 * 0.12) * 0.75);
		sootk *= flat_k * (1.0 - 0.7 * smoothstep(0.1, 0.8, restore));
		vec3 soot = soot_col * (0.7 + 1.5 * la) + rock_col * 0.08 * n3;
		float clinker = smoothstep(0.58, 0.8, n3);
		alb = mix(alb, mix(soot, soot * 1.9 + rock_col * 0.1, clinker * 0.5), sootk * 0.94);
		rough = mix(rough, mix(0.96, 0.5, clinker), sootk);
		// Ash: pale drifts lying along the wind, mostly out on the plain, a dusting on the soot.
		float comb = fbm(vec2(ws.x * 0.022, ws.y * 0.13) + 31.0);
		float out_k = smoothstep(works_r * 0.5, works_r * 1.3, zr + (n2 - 0.5) * 12.0);
		float drift = smoothstep(0.44, 0.64, comb * 0.7 + st * 0.3 + (n3 - 0.5) * 0.16) * mix(0.35, 1.0, out_k);
		alb = mix(alb, ash_col * (0.62 + 0.75 * la) * mix(0.9, 1.08, n3), drift * 0.82 * flat_k);
		rough = mix(rough, 0.97, drift * flat_k);
	}
	vec3 em = vec3(0.0);
	vec3 lean = vec3(0.0);
	if (slag > 0.001) {
		// The crust itself, burst fine as it cooled.
		float burst = smoothstep(0.4, 0.55, n2 + (n3 - 0.5) * 0.4) * (1.0 - smoothstep(60.0, 90.0, dist));
		if (burst > 0.01) {
			lean = relief(nrm_d, q, qx, qy, tw, 0.33) * burst * 1.1;
		}
		// Tipped load by load: black glass, grey ash, rust and burnt ochre lie in beds, bent and broken off.
		float bed = by * 0.6 + n3 * 1.5 + n2 * 1.6 + (lb - 0.45) * 1.7;
		float t1 = vnoise(vec2(bed, n1 * 4.0 + 3.7));
		float t2 = vnoise(vec2(bed * 2.7 + 9.0, n1 * 3.0));
		vec3 sl = mix(vec3(0.15, 0.147, 0.148), vec3(0.27, 0.266, 0.268), smoothstep(0.42, 0.58, t1));
		sl = mix(sl, vec3(0.27, 0.135, 0.085), smoothstep(0.62, 0.7, t2) * 0.7);
		sl = mix(sl, vec3(0.3, 0.22, 0.14), smoothstep(0.24, 0.14, t2) * smoothstep(0.35, 0.6, t1) * 0.7);
		// Ash and grit settle where it is level.
		float lies = smoothstep(0.75, 0.93, n.y + (n3 - 0.5) * 0.25 + (grit.w - 0.3) * 0.2);
		sl = mix(sl * (0.44 + 1.7 * lb), mix(vec3(0.11, 0.11, 0.12), vec3(0.36, 0.35, 0.35), smoothstep(0.4, 0.58, n2 * 0.4 + n3 * 0.6)) * (0.3 + 2.0 * grit.w), lies);
		float glass = smoothstep(0.5, 0.36, t1) * (1.0 - lies);
		alb = mix(alb, sl, min(slag * 1.3, 1.0) * (1.0 - 0.3 * smoothstep(0.6, 0.9, n2) * (1.0 - slope)));
		// Its foot lies in the dust of the yard: the wind has blown it up the first metre, higher in the hollows.
		float blown = mix(0.16, 0.95, smoothstep(0.32, 0.68, n3));
		float foot = 1.0 - smoothstep(0.35, 1.0, wpos.y / blown + (lb - 0.45) * 0.5);
		// The colour the ground has just here, soot and all (as for the flats above).
		float by_works = 1.0 - smoothstep(works_r * 0.45, works_r * 1.15, length(site_p) + (n2 - 0.5) * 26.0 + (n1 - 0.5) * 18.0);
		by_works = max(by_works, smoothstep(0.6, 0.78, n2 * 0.55 + n1 * 0.45 + n3 * 0.12) * 0.75) * site_zone;
		by_works *= 0.94 * (1.0 - 0.7 * smoothstep(0.1, 0.8, restore));
		vec3 sooty = soot_col * (0.7 + 1.5 * la) + rock_col * 0.08 * n3;
		vec3 yard = mix(dust, mix(sooty, sooty * 1.9 + rock_col * 0.1, smoothstep(0.58, 0.8, n3) * 0.5), by_works);
		alb = mix(alb, yard, foot);
		glass *= 1.0 - foot;
		rough = mix(rough, mix(0.9, 0.6, glass), slag);
		spec = mix(spec, mix(0.3, 0.42, glass), slag);
		if (ember > 0.001 && dist < 160.0) {
			// Still-warm slag: the crust has burst into plates, and the heat shows deep in some of the cracks,
			// most of it low on the heap. The burnt lip and the dark wall of a crack stay when it has gone out.
			vec3 wob = vnoise33(q * 1.3) - 0.5;
			vec4 cr = plates(q * 0.46 + wob * 0.3);
			cr.w += (vnoise3(q * 7.0) - 0.5) * 0.035 + (lb - 0.45) * 0.03;
			// Measured along the surface: where a crack runs level with it, it would open into a pool.
			cr.w /= max(length(cr.xyz - n * dot(cr.xyz, n)), 0.12);
			float open = smoothstep(0.34, 0.62, vnoise3(qs * 0.21 + 13.0) + (n3 - 0.5) * 0.3);
			float wide = 0.006 + 0.026 * open;
			float aa = 0.3 * length(fwidth(q)) + 0.002;
			// The far wall of a crack is the one we see into it.
			vec3 eye = normalize(transpose(mat3(VIEW_MATRIX)) * VIEW);
			eye = mat3(site_inv) * eye;
			float inner = cr.w + clamp(dot(cr.xyz, eye), -1.0, 1.0) * wide * 0.4;
			float gap = 1.0 - smoothstep(wide - aa, wide + aa, cr.w);
			float lip = (1.0 - smoothstep(wide, wide + 0.035, cr.w)) * (1.0 - smoothstep(30.0, 90.0, dist));
			alb *= 1.0 - 0.5 * lip;
			alb = mix(alb, vec3(0.012, 0.009, 0.008), gap);
			lean = mix(lean, -cr.xyz * 0.9, lip) * (1.0 - gap);
			float low = 1.0 - smoothstep(0.0, 9.0, wpos.y - n2 * 4.0);
			float hot = open * (0.3 + 0.7 * low);
			float core = 1.0 - smoothstep(0.0, wide * 0.9 + aa, inner);
			vec3 glow = mix(ember_col * vec3(0.55, 0.3, 0.2), vec3(1.0, 0.5, 0.13) * 1.5, core * core * smoothstep(0.35, 0.9, hot));
			em = (glow * core * gap + ember_col * 0.03 * lip) * hot * (1.0 - foot) * min(ember, 1.0) * 2.4 * (1.0 - restore);
		}
	}
	float flat_ = 1.0 - smoothstep(0.25, 0.6, slope);
	if (restore > 0.001) {
		float lg = bright(tex_g, q, qx, qy, tw, 0.42, OUTPUT_IS_SRGB);
		// Preserve texture through the lichen and break up large red patches
		// with the same fine leaf detail that drives the meadow.
		float cover = clamp(0.12 + lg * 1.9, 0.2, 1.25);
		// Mats of small leaves with ragged edges, not a wash of colour: the tallest leaves reach out first.
		float tuft = (lg - 0.4) * 1.5 + (n3 - 0.5) * 0.9;
		// It takes hold in the rough of a face first and leaves its bare stone to be seen.
		float hold = mix(smoothstep(0.62, 0.3, lb), 1.0, flat_) * smoothstep(0.12, 0.34, lg + (n3 - 0.5) * 0.5);
		float lich = (1.0 - smoothstep(0.42, 0.62, n3 * 0.6 + n2 * 0.6 - restore * 0.6)) * smoothstep(0.0, 0.3, restore);
		alb = mix(alb, seen(lichen_col, OUTPUT_IS_SRGB) * (0.35 + 0.42 * n3) * cover, smoothstep(0.5, 0.75, lich * hold * mix(0.5, 1.0, smoothstep(0.2, 0.7, restore)) + tuft) * step(0.03, lich) * 0.85 * mix(0.75, 1.0, flat_));
		float red = (1.0 - smoothstep(0.36, 0.68, n2 + slope * 0.9 - restore * 0.32 + (n1 - 0.5) * 0.4)) * smoothstep(0.15, 0.55, restore) * flat_;
		alb = mix(alb, mix(redleaf_col, vec3(0.42, 0.27, 0.13), 0.68) * 0.85 * cover, smoothstep(0.55, 0.8, red * 0.85 + tuft) * step(0.03, red) * 0.9);
		float dry = (1.0 - n2) * 0.8 + slope * 0.9 + (n1 - 0.5) * 0.6 + (n3 - 0.5) * 0.25;
		float green = (1.0 - smoothstep(0.24, 0.55, dry - restore * 0.16)) * smoothstep(0.36, 0.9, restore) * flat_;
		alb = mix(alb, mix(seen(green_col, OUTPUT_IS_SRGB), rock_col, 0.24) * cover * (0.38 + 0.48 * lg) * mix(0.8, 1.2, n3), smoothstep(0.38, 0.62, green + tuft) * step(0.03, green) * 0.9);
		rough = mix(rough, 0.82, max(red, green));
	}
	alb *= mix(0.84, 1.06, n1);
	if (rim_r > 0.0) {
		alb = mix(alb, seen(rim_col, OUTPUT_IS_SRGB) * (0.7 + 0.6 * la) * mix(0.9, 1.08, n2), smoothstep(rim_r * 0.72, rim_r * 0.98, length(site_p) + (n3 - 0.5) * 6.0) * (1.0 - slag) * (1.0 - 0.75 * restore));  // a green base keeps its green to the edge
	}
	float nk = mix(1.0, 0.5, smoothstep(12.0, 50.0, dist)) * (1.0 - smoothstep(60.0, 260.0, dist));  // full relief far off only glitters
	vec3 sand = vec3(0.0);
	if (mb < 0.99) {
		vec2 k = texture(nrm_a, p * scale_a).rg * 2.0 - 1.0;
		sand = vec3(k.x, 0.0, -k.y) * 0.4;
	}
	float stone = max(mb, slag * smoothstep(0.93, 0.7, n.y));
	vec3 wn = normalize(n + (mix(sand + grit.xyz * 0.9, face.xyz, stone) + lean) * nk);
	// The hollows of the relief hold the shade the sun does not draw: much of a pit lies out of it.
	vec3 dent = (wn - n * dot(wn, n)) * (1.0 - 0.6 * restore);
	alb *= clamp(1.0 + dent.y * 0.7 - length(dent) * 0.45, 0.6, 1.3);
	ALBEDO = OUTPUT_IS_SRGB ? alb : pow(max(alb, vec3(0.0)), vec3(2.2));
	// Back from the site's frame to the world (site_inv has no scale), then to view space.
	NORMAL = normalize((VIEW_MATRIX * vec4(transpose(mat3(site_inv)) * wn, 0.0)).xyz);
	ROUGHNESS = rough;
	SPECULAR = spec;
	EMISSION = OUTPUT_IS_SRGB ? em : pow(em, vec3(2.2));
}
