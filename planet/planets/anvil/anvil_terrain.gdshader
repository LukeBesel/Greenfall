shader_type spatial;
// [planet-anvil] Anvil terrain beyond the field (env.gd builds the heightfield), the core pit's
// benches and the slag heaps. Any texture is recoloured to the planet palette from its luminance:
// iron-oxide dust on the flats, layered sediment strata with dark desert-varnish streaks on mesa
// walls and pit risers. Restoring spreads crusty lichen first, then red-leaf groundcover, then
// green in the hollows; slag = 1 makes it dark glassy foundry slag (which greens over too).
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D tex_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_a : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_b : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_b : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_g : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 dust_col = vec3(0.78, 0.4, 0.24);
uniform vec3 rock_col = vec3(0.52, 0.27, 0.17);
uniform vec3 band_col = vec3(0.86, 0.56, 0.38);
uniform vec3 lichen_col = vec3(0.44, 0.54, 0.3);
uniform vec3 redleaf_col = vec3(0.62, 0.12, 0.1);
uniform vec3 green_col = vec3(0.3, 0.52, 0.2);
uniform float scale_a = 0.14;
uniform float scale_b = 0.07;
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

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + 17.3;
		a *= 0.5;
	}
	return v;
}

float lum(vec3 c) {
	return dot(c, vec3(0.3, 0.55, 0.15));
}

vec3 two_scale(sampler2D t, vec2 p, float s) {
	vec3 a = texture(t, p * s).rgb;
	vec3 b = texture(t, p * s * 0.21 + vec2(0.37, 0.71)).rgb;
	return mix(a, b, 0.4);
}

vec3 nrm_ws(sampler2D t, vec2 p, float s, vec3 n, float k) {
	vec3 tn = texture(t, p * s).rgb * 2.0 - 1.0;
	return normalize(n * max(tn.z, 0.2) + vec3(1.0, 0.0, 0.0) * tn.x * k + vec3(0.0, 0.0, 1.0) * -tn.y * k);
}

void vertex() {
	wpos = (site_inv * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((site_inv * MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	cam_d = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	vec2 site_p = wpos.xz;
	vec2 p = site_p + site_shift;
	vec3 n = normalize(wnrm);
	float slope = 1.0 - clamp(n.y, 0.0, 1.0);
	float n1 = fbm(p * 0.011);
	float n2 = fbm(p * 0.06 + 11.0);
	float n3 = fbm(p * 0.23 + 5.0);
	float dist = cam_d;
	// Dust: the texture's detail, recoloured.
	float la = lum(two_scale(tex_a, p, scale_a));
	vec3 dust = dust_col * la * 1.9 * mix(0.86, 1.1, n2);
	// Rock: triplanar so cliffs don't smear.
	vec3 tw = pow(abs(n), vec3(4.0));
	tw /= (tw.x + tw.y + tw.z);
	float lb = lum(two_scale(tex_b, p, scale_b)) * tw.y + lum(two_scale(tex_b, wpos.zy, scale_b)) * tw.x + lum(two_scale(tex_b, wpos.xy, scale_b)) * tw.z;
	float by = wpos.y + (fbm(p * 0.018) - 0.5) * 9.0;
	float layer = smoothstep(0.3, 0.75, fbm(vec2(by * 0.21, n1 * 2.0)));
	float fine = sin(by * 2.3 + n3 * 2.0) * 0.5 + 0.5;
	vec3 rock = mix(rock_col, band_col, layer * strata) * lb * 1.9 * mix(0.9, 1.05, fine * strata);
	float varnish = smoothstep(0.55, 0.85, vnoise(vec2((wpos.x + wpos.z) * 0.3, wpos.y * 0.025 + n1)));
	rock *= mix(1.0, 0.68, varnish * strata * slope);
	float mb = smoothstep(0.3, 0.55, slope + (n2 - 0.5) * 0.16);
	vec3 alb = mix(dust, rock, mb);
	float rough = mix(0.95, 0.88, mb);
	float spec = 0.35;
	// Wind-scoured streaks and faint ripples on the flats.
	vec2 ws = vec2(dot(p, vec2(0.83, 0.56)), dot(p, vec2(-0.56, 0.83)));
	float st = fbm(vec2(ws.x * 0.01, ws.y * 0.045) + 5.0);
	alb *= mix(0.88, 1.08, smoothstep(0.3, 0.7, st) * (1.0 - mb));
	float ph = ws.x * 2.0 + fbm(p * 0.09) * 9.0;
	float rk = ripple * (1.0 - mb) * (1.0 - smoothstep(30.0, 140.0, dist));
	alb *= 1.0 + sin(ph) * 0.04 * rk;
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
	if (slag > 0.001) {
		vec3 sl = vec3(0.07, 0.055, 0.05) * (0.7 + 0.7 * n3) + rock_col * 0.1 * la;
		alb = mix(alb, sl, slag * (1.0 - 0.35 * smoothstep(0.6, 0.9, n2) * (1.0 - slope)));
		rough = mix(rough, 0.32, slag * (0.4 + 0.6 * n3));
		spec = mix(spec, 0.6, slag);
	}
	vec3 em = vec3(0.0);
	if (slag > 0.001 && ember > 0.001) {
		// Still-warm slag: thin glowing cracks, brighter low on the heap, dim by distance.
		float cr = 1.0 - smoothstep(0.0, 0.035, abs(fbm(p * 0.35 + wpos.y * 0.2) - 0.5));
		float low = 1.0 - smoothstep(0.0, 9.0, wpos.y - (fbm(p * 0.05) * 4.0));
		em = ember_col * cr * (0.35 + 0.65 * low) * ember * (1.0 - restore);
	}
	float flat_ = 1.0 - smoothstep(0.25, 0.6, slope);
	if (restore > 0.001) {
		float lg = lum(two_scale(tex_g, p, 0.25));
		// Preserve texture through the lichen and break up large red patches
		// with the same fine leaf detail that drives the meadow.
		float cover = clamp(0.42 + lg * 1.25, 0.42, 1.1);
		float lich = (1.0 - smoothstep(0.42, 0.62, n3 * 0.6 + n2 * 0.6 - restore * 0.6)) * smoothstep(0.0, 0.3, restore);
		alb = mix(alb, lichen_col * (0.35 + 0.42 * n3) * cover, lich * 0.74 * mix(0.55, 1.0, flat_));
		float red = (1.0 - smoothstep(0.36, 0.68, n2 + slope * 0.9 - restore * 0.32 + (n1 - 0.5) * 0.4)) * smoothstep(0.15, 0.55, restore) * flat_;
		alb = mix(alb, mix(redleaf_col, rock_col, 0.38) * cover, red * 0.57);
		float dry = (1.0 - n2) * 0.8 + slope * 0.9 + (n1 - 0.5) * 0.6 + (n3 - 0.5) * 0.25;
		float green = (1.0 - smoothstep(0.24, 0.55, dry - restore * 0.16)) * smoothstep(0.36, 0.9, restore) * flat_;
		alb = mix(alb, mix(green_col, rock_col, 0.24) * cover * (0.38 + 0.48 * lg) * mix(0.8, 1.2, n3), green * 0.86);
		rough = mix(rough, 0.82, max(red, green));
	}
	alb *= mix(0.84, 1.06, n1);
	if (rim_r > 0.0) {
		alb = mix(alb, rim_col * (0.7 + 0.6 * la) * mix(0.9, 1.08, n2), smoothstep(rim_r * 0.72, rim_r * 0.98, length(site_p) + (n3 - 0.5) * 6.0) * (1.0 - slag) * (1.0 - 0.75 * restore));  // a green base keeps its green to the edge
	}
	float nk = 0.6 * (1.0 - smoothstep(60.0, 260.0, dist));
	vec3 wn = mix(nrm_ws(nrm_a, p, scale_a, n, nk), nrm_ws(nrm_b, p, scale_b, n, nk * tw.y), mb);
	ALBEDO = alb;
	// Back from the site's frame to the world (site_inv has no scale), then to view space.
	NORMAL = normalize((VIEW_MATRIX * vec4(transpose(mat3(site_inv)) * wn, 0.0)).xyz);
	ROUGHNESS = rough;
	SPECULAR = spec;
	EMISSION = em;
}
