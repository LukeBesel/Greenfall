shader_type spatial;
// [rime-finish] The lead that opens in Rime's ice at 100% clean (planet/planets/rime/rime_finish.gd).
// A ribbon laid on the ground along the crack. UV = (metres across, metres along), UV2.x = the
// widest half width of open water at this point (0 on the side cracks, which stay hairlines).
// front: how far along the crack has run (m). open: 0 hairline .. 1 open water.
// glow: the warm light from below. Layers from the middle out: dark water, a blue-green ice wall
// (drawn as depth), a frosted broken lip that fades into the ground.
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx, shadows_disabled;

uniform float front = 0.0;
uniform float open = 0.0;
uniform float glow = 0.0;
uniform float t_slow = 0.0;
uniform vec3 water_col : source_color = vec3(0.012, 0.045, 0.06);
uniform vec3 wall_deep : source_color = vec3(0.03, 0.2, 0.27);
uniform vec3 wall_top : source_color = vec3(0.34, 0.56, 0.66);
uniform vec3 lip_col : source_color = vec3(0.93, 0.96, 1.0);
uniform vec3 warm_col : source_color = vec3(1.0, 0.56, 0.2);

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

void fragment() {
	float s = UV.y;
	float wig = (facet(s * 0.55 + 3.0) - 0.5) * 0.7 + (facet(s * 2.3 + 11.0) - 0.5) * 0.16;
	float a = UV.x - wig * step(0.001, UV2.x) - (facet(s * 1.9 + 5.0) - 0.5) * 0.12;
	float side = a < 0.0 ? 17.0 : 0.0;
	float d = abs(a);
	// The crack arrives, then the water opens a few metres behind it.
	float reach = 1.0 - smoothstep(front - 0.6, front, s);
	float behind = 1.0 - smoothstep(front - 9.0, front - 1.0, s);
	float jag = 0.72 + 0.56 * facet(s * 0.8 + side) + 0.14 * facet(s * 3.1 + side * 2.0);
	float ww = UV2.x * open * jag * mix(behind, 1.0, smoothstep(0.85, 1.0, open));
	float wallw = 0.05 + 0.34 * clamp(ww * 1.4, 0.0, 1.0);
	float lipw = 0.1 + 0.6 * clamp(ww * 2.0, 0.0, 1.0);
	float hair = 0.022 + 0.02 * facet(s * 4.0);
	float aa = fwidth(d) * 1.2 + 0.004;

	float k_water = (1.0 - smoothstep(ww - aa, ww + aa, d)) * step(0.02, ww);
	float k_wall = 1.0 - smoothstep(ww + wallw - aa, ww + wallw + aa, d);
	float k_lip = 1.0 - smoothstep(ww + wallw, ww + wallw + lipw, d);
	float k_hair = 1.0 - smoothstep(hair, hair + aa * 2.0, d);
	k_wall *= step(0.02, ww);
	k_lip *= mix(0.22, 0.62, clamp(ww * 3.0, 0.0, 1.0)) * (0.6 + 0.4 * vnoise(vec2(a * 5.0, s * 5.0)));

	// Depth down the wall: 0 at the ice surface, 1 at the waterline.
	float wt = clamp(1.0 - (d - ww) / max(wallw, 0.001), 0.0, 1.0);
	vec3 wall = mix(wall_top, wall_deep, smoothstep(0.0, 1.0, wt));
	wall *= 0.85 + 0.3 * facet(s * 6.0 + side);

	// Slow warm shapes under the water, strongest along the middle.
	float mid = 1.0 - clamp(d / max(ww, 0.001), 0.0, 1.0);
	float blobs = vnoise(vec2(a * 0.9, s * 0.35 - t_slow * 0.05)) * 0.6 + vnoise(vec2(a * 2.2 + 4.0, s * 0.9 + t_slow * 0.08)) * 0.4;
	float under = glow * smoothstep(0.1, 1.0, mid) * (0.06 + 0.94 * smoothstep(0.36, 0.9, blobs));
	float ripple = vnoise(vec2(a * 3.0 + t_slow * 0.22, s * 2.4 - t_slow * 0.17));

	vec3 col = mix(vec3(0.07, 0.15, 0.2), lip_col, 1.0 - k_hair * (1.0 - k_wall));
	col = mix(col, lip_col, k_lip * (1.0 - k_hair));
	col = mix(col, wall, k_wall);
	col = mix(col, water_col, k_water);
	ALBEDO = col;
	ROUGHNESS = mix(0.55, 0.05 + 0.06 * ripple, k_water);
	SPECULAR = mix(0.4, 0.7, k_water);
	EMISSION = mix(vec3(0.7, 0.2, 0.05), warm_col, under) * under * 0.6 * k_water
		+ warm_col * glow * 0.1 * wt * wt * k_wall * (1.0 - k_water)
		+ wall * 0.02 * k_wall * (1.0 - k_water);
	ALPHA = reach * max(max(k_water, k_wall), max(k_lip, k_hair * 0.9));
}
