shader_type spatial;
// [rime-finish] The lead that opens in Rime's ice at 100% clean (planet/planets/rime/rime_finish.gd).
// A ribbon laid on the ground along the crack. UV = (metres across, metres along), UV2.x = the
// widest half width of open water at this point (0 on the side cracks, which stay hairlines),
// UV2.y = how far this vertex rises from its ground to the water's level once the water opens.
// front: how far along the crack has run (m). open: 0 hairline .. 1 open water.
// glow: the warm light from below. Layers from the middle out: dark water, a blue-green ice wall
// (drawn as depth), a frosted broken lip that fades into the ground.
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx, shadows_disabled;

uniform float front = 0.0;
uniform float open = 0.0;
uniform float glow = 0.0;
uniform float t_slow = 0.0;
uniform float glow_gain = 0.26;
uniform vec3 water_col : source_color = vec3(0.012, 0.045, 0.06);
uniform vec3 wall_deep : source_color = vec3(0.03, 0.2, 0.27);
uniform vec3 wall_top : source_color = vec3(0.34, 0.56, 0.66);
uniform vec3 lip_col : source_color = vec3(0.8, 0.86, 0.94);
uniform vec3 warm_col : source_color = vec3(0.9, 0.5, 0.17);
uniform vec3 plate_col : source_color = vec3(0.56, 0.69, 0.79);

float h11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

// Straight-line noise: facets, not waves, so an edge reads as broken ice.
float facet(float x) {
	float i = floor(x);
	return mix(h11(i), h11(i + 1.0), fract(x));
}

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

// Broken plates of thin ice on the water: x = distance to the plate's edge, y = its own number.
vec2 plates(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 9.0;
	float d2 = 9.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = vec2(h21(i + g), h21(i + g + 7.3));
			float d = length(g + o - f);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				id = h21(i + g + 3.1);
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return vec2(d2 - d1, id);
}

void vertex() {
	// The ribbon lies on the ground while it is a hairline; where the water opens, the ice
	// comes up to the water's one level (UV2.y, at most a hand or two).
	float behind_v = 1.0 - smoothstep(front - 9.0, front - 1.0, UV.y);
	float wv = UV2.x * open * mix(behind_v, 1.0, smoothstep(0.85, 1.0, open));
	VERTEX.y += UV2.y * smoothstep(0.0, 0.5, wv);
}

void fragment() {
	float s = UV.y;
	float wig = (facet(s * 0.55 + 3.0) - 0.5) * 0.7 + (facet(s * 2.3 + 11.0) - 0.5) * 0.16
		+ (vnoise(vec2(s * 0.9, 2.0)) - 0.5) * 0.3;
	float a = UV.x - wig * step(0.001, UV2.x) - (facet(s * 1.9 + 5.0) - 0.5) * 0.12;
	float side = a < 0.0 ? 17.0 : 0.0;
	float d = abs(a);
	// The crack arrives, then the water opens a few metres behind it.
	float reach = 1.0 - smoothstep(front - 0.6, front, s);
	float behind = 1.0 - smoothstep(front - 9.0, front - 1.0, s);
	float jag = 0.72 + 0.56 * facet(s * 0.8 + side) + 0.14 * facet(s * 3.1 + side * 2.0);
	float ww = UV2.x * open * jag * mix(behind, 1.0, smoothstep(0.85, 1.0, open));
	float wallw = 0.05 + 0.34 * clamp(ww * 1.4, 0.0, 1.0);
	float lip_n = vnoise(vec2(a * 1.3 + side, s * 0.8));
	float lipw = 0.1 + (0.55 + 0.9 * lip_n) * clamp(ww * 2.0, 0.0, 1.0);
	// The hairline: a dark split a hand wide with a thin edge of fresh frost either side.
	float hair = 0.05 + 0.03 * facet(s * 4.0);
	float frost_w = 0.05 + 0.035 * facet(s * 7.0 + side);
	float aa = fwidth(d) * 1.2 + 0.004;

	float k_water = (1.0 - smoothstep(ww - aa, ww + aa, d)) * step(0.02, ww);
	float k_wall = 1.0 - smoothstep(ww + wallw - aa, ww + wallw + aa, d);
	// The frosted lip: rime and blown snow, thick at the break and thinning out unevenly.
	float k_lip = pow(1.0 - smoothstep(ww + wallw * 0.6, ww + wallw + lipw, d), 1.6);
	float k_hair = 1.0 - smoothstep(hair, hair + aa * 2.0, d);
	float k_frost = (1.0 - smoothstep(hair + frost_w, hair + frost_w + aa * 2.0, d)) * (1.0 - k_hair);
	k_wall *= step(0.02, ww);
	k_lip *= mix(0.22, 0.7, clamp(ww * 3.0, 0.0, 1.0)) * (0.45 + 0.55 * vnoise(vec2(a * 4.0, s * 4.0))) * (0.7 + 0.3 * vnoise(vec2(a * 17.0, s * 17.0)));
	// The wall's top edge is broken, not a ruled line.
	k_wall *= 0.55 + 0.45 * smoothstep(0.2, 0.6, vnoise(vec2(a * 6.0 + side, s * 3.0)) + (1.0 - clamp((d - ww) / max(wallw, 0.001), 0.0, 1.0)));

	// Depth down the wall: 0 at the ice surface, 1 at the waterline.
	float wt = clamp(1.0 - (d - ww) / max(wallw, 0.001), 0.0, 1.0);
	vec3 wall = mix(wall_top, wall_deep, smoothstep(0.0, 1.0, wt));
	wall *= 0.85 + 0.3 * facet(s * 6.0 + side);

	// Slow warm shapes under the water, strongest along the middle.
	float mid = 1.0 - clamp(d / max(ww, 0.001), 0.0, 1.0);
	float blobs = vnoise(vec2(a * 0.9, s * 0.35 - t_slow * 0.05)) * 0.6 + vnoise(vec2(a * 2.2 + 4.0, s * 0.9 + t_slow * 0.08)) * 0.4;
	float ripple = vnoise(vec2(a * 3.0 + t_slow * 0.22, s * 2.4 - t_slow * 0.17));
	// Deep and calm: broad soft shapes far below, dimmed by the water over them.
	float under = glow * smoothstep(0.0, 0.85, mid) * (0.16 + 0.84 * smoothstep(0.25, 0.95, blobs)) * (0.82 + 0.18 * ripple);
	// Thin plates of broken ice, more of them along the edges; they drift a hand's width a minute.
	vec2 pl = plates(vec2(a * 1.7 + s * 0.2, s * 1.1) + vec2(t_slow * 0.004, t_slow * 0.002));
	float at_edge = smoothstep(0.3, 0.95, d / max(ww, 0.001));
	float k_plate = smoothstep(0.07, 0.13, pl.x) * step(mix(0.97, 0.6, at_edge), pl.y) * smoothstep(0.55, 0.95, open) * k_water * step(0.5, UV2.x);
	float plate_edge = 1.0 - smoothstep(0.13, 0.3, pl.x);

	vec3 col = mix(vec3(0.025, 0.065, 0.095), lip_col, 1.0 - k_hair * (1.0 - k_wall));
	col = mix(col, vec3(0.94, 0.97, 1.0), k_frost * (1.0 - k_wall));
	col = mix(col, lip_col, k_lip * (1.0 - k_hair));
	col = mix(col, wall, k_wall);
	col = mix(col, water_col, k_water);
	col = mix(col, mix(plate_col, vec3(0.3, 0.48, 0.58), plate_edge * 0.8) * (0.86 + 0.14 * pl.y), k_plate);
	ALBEDO = col;
	ROUGHNESS = mix(0.55, mix(0.05 + 0.06 * ripple, 0.7, k_plate), k_water);
	SPECULAR = mix(0.4, mix(0.7, 0.3, k_plate), k_water);
	EMISSION = mix(vec3(0.42, 0.15, 0.04), warm_col, under) * under * glow_gain * k_water * (1.0 - k_plate * 0.85)
		+ warm_col * glow * 0.05 * wt * wt * k_wall * (1.0 - k_water)
		+ wall * 0.02 * k_wall * (1.0 - k_water);
	// The crack starts as nothing: no blunt end where the ribbon begins.
	reach *= smoothstep(0.6, 2.6, s);
	if (UV2.x < 0.001) {
		// A side crack (UV2.y = metres along itself): it leaves the water's edge once the water
		// beside its root is nearly open, and creeps out from there.
		float s_root = s - UV2.y;
		float opened = open * mix(1.0 - smoothstep(front - 9.0, front - 1.0, s_root), 1.0, smoothstep(0.85, 1.0, open));
		float grown = smoothstep(0.7, 1.0, opened) * 9.0;
		reach = 1.0 - smoothstep(grown - 0.8, grown, UV2.y);
		reach *= step(0.001, grown);
	}
	ALPHA = reach * max(max(k_water, k_wall), max(k_lip, max(k_hair * 0.95, k_frost * 0.8 * (1.0 - k_wall))));
}
