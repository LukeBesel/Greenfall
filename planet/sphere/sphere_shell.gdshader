shader_type spatial;
// [orbit] Far shell as a hex map (SphereShell): one flat colour per big hex from the aggregated
// shares of its fine hexes (junk / cleaned / green / water), a per-biome palette, cities and hub
// sites, and a thin outline on every big hex that fades when the hexes get too small on screen.
// [water] Seas and lakes from the air: water share and water dirt are blended across the hexes at
// every corner (UV.y / UV2.y name the neighbours, see sphere_shell.gd), so coasts are smooth curves
// with a teal shallow band and a soft sand/foam line; polluted water is a dull olive-brown with dark
// oily slicks and turns deep blue as it is cleaned; a slow swell mottles it and breaks the sun's
// sheen (rougher than before: a broad soft glint path, not a hard dot).

#ifdef CB_PATTERN  // art/hatch.gd
#include "res://art/shaders/cb_hatch.gdshaderinc"
#endif

uniform sampler2D shell_a : filter_nearest;
uniform sampler2D shell_b : filter_nearest;
uniform sampler2D shell_c : filter_nearest, hint_default_black;  // [water] R = water dirt
uniform int shell_w = 512;
uniform sampler2D tex_noise : source_color, filter_linear_mipmap, repeat_enable;
// [planet-world] Far trash and swept soil from orbit; per planet (SphereStreamer.far_look).
uniform vec3 far_dark = vec3(0.11, 0.1, 0.1);
uniform vec3 far_mid = vec3(0.44, 0.34, 0.24);
uniform vec3 far_pale = vec3(0.7, 0.66, 0.56);
uniform vec3 far_rust = vec3(0.52, 0.22, 0.14);
uniform vec3 far_clean = vec3(0.56, 0.54, 0.40);
uniform vec4 orbit_land = vec4(0.0);  // rgb instead of the biome palette, a = how much
uniform vec3 orbit_grass_lo = vec3(0.50, 0.66, 0.26);
uniform vec3 orbit_grass_hi = vec3(0.14, 0.50, 0.20);
uniform vec3 orbit_sea = vec3(1.0);  // times the clean water's colour
uniform float outline = 0.38;
uniform float glow = 1.0;

varying flat vec4 sa;
varying flat vec4 sb;
varying vec3 wpos;
varying vec3 wnrm;
varying float wsh;   // [water] water share, blended across the hexes meeting at each corner
varying vec2 wdn;    // [water] (sum of share * dirt, sum of share) over those hexes

void vertex() {
	int idx = int(UV2.x + 0.5);
	ivec2 px = ivec2(idx % shell_w, idx / shell_w);
	sa = texelFetch(shell_a, px, 0);
	sb = texelFetch(shell_b, px, 0);
	// [water] The two other hexes at this corner (the centre names itself twice).
	int i1 = int(UV.y + 0.5);
	int i2 = int(UV2.y + 0.5);
	ivec2 p1 = ivec2(i1 % shell_w, i1 / shell_w);
	ivec2 p2 = ivec2(i2 % shell_w, i2 / shell_w);
	float w0 = sa.a;
	float w1 = texelFetch(shell_a, p1, 0).a;
	float w2 = texelFetch(shell_a, p2, 0).a;
	wsh = (w0 + w1 + w2) / 3.0;
	wdn = vec2(w0 * texelFetch(shell_c, px, 0).r + w1 * texelFetch(shell_c, p1, 0).r + w2 * texelFetch(shell_c, p2, 0).r, w0 + w1 + w2);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(VERTEX, 0.0)).xyz);
}

// [water] Cheap 3D value noise for the sea (the rubble texture has edges that read as junk).
float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.71, 0.113, 0.419));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1.0, 0.0, 0.0)), f.x),
			mix(hash3(i + vec3(0.0, 1.0, 0.0)), hash3(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0.0, 0.0, 1.0)), hash3(i + vec3(1.0, 0.0, 1.0)), f.x),
			mix(hash3(i + vec3(0.0, 1.0, 1.0)), hash3(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}

vec3 tri(sampler2D t, vec3 p, vec3 w) {
	return texture(t, p.yz).rgb * w.x + texture(t, p.xz).rgb * w.y + texture(t, p.xy).rgb * w.z;
}

void fragment() {
	float junk = sa.r;
	float clean = sa.g;
	float green = sa.b;
	float water = sa.a;
	int bi = clamp(int(sb.r * 255.0 / 17.0 + 0.5), 0, 11);
	float city = sb.g;
	float site = sb.b;
	float land = max(1.0 - water, 1e-3);

	vec3 w = pow(abs(wnrm), vec3(4.0));
	w /= dot(w, vec3(1.0));
	float n = dot(tri(tex_noise, wpos * 0.004, w), vec3(0.333));
	float n2 = dot(tri(tex_noise, wpos * 0.017, w), vec3(0.333));

	// Keep the lookup tables local. GLES retains global array names on each shader compile.
	// Junk-covered ground per biome (PlanetData.BIOMES order).
	const vec3 BIOME[12] = vec3[12](
		vec3(0.60, 0.30, 0.15),  // rustlands
		vec3(0.42, 0.39, 0.40),  // sprawl
		vec3(0.52, 0.28, 0.55),  // neon_coast
		vec3(0.42, 0.40, 0.20),  // fungal_marsh
		vec3(0.84, 0.64, 0.36),  // dust_dunes
		vec3(0.86, 0.90, 0.97),  // frostcap
		vec3(0.36, 0.30, 0.46),  // old_capital
		vec3(0.20, 0.30, 0.36),  // lake
		vec3(0.76, 0.60, 0.42),  // dust_flats
		vec3(0.70, 0.80, 0.90),  // frozen_port
		vec3(0.28, 0.44, 0.46),  // sunken_city
		vec3(0.56, 0.60, 0.38)   // cradle_landing
	);
	vec3 base = mix(BIOME[bi], orbit_land.rgb, orbit_land.a);
	vec3 dirt = base * (0.92 + 0.25 * (n - 0.45));
	// [v1world] Trashed ground reads as trash from orbit and on the intro fall: a mottle of dark bags,
	// rust and sun-bleached paper over grimy soil (the biome only tints it), until the cell is cleaned.
	// Three scales, so it reads at every height of the fall (blotches of heaps, streets of litter, specks).
	float tn = dot(tri(tex_noise, wpos * 0.009, w), vec3(0.333)) * 0.55 + dot(tri(tex_noise, wpos * 0.045, w), vec3(0.333)) * 0.45;
	float tn2 = dot(tri(tex_noise, wpos * 0.031, w), vec3(0.333)) * 0.5 + dot(tri(tex_noise, wpos * 0.13, w), vec3(0.333)) * 0.5;
	vec3 trash = mix(far_dark, far_mid, smoothstep(0.38, 0.52, tn));
	trash = mix(trash, far_pale, smoothstep(0.52, 0.6, tn2) * 0.75);
	trash = mix(trash, far_rust, smoothstep(0.56, 0.62, tn) * 0.5);
	dirt = mix(dirt * 0.65, trash, 0.72);
	vec3 cleaned = mix(base, far_clean, 0.7);  // fresh cleared soil
	// Greener the further it got: planted (light) -> restored (lush).
	float gl = green / land;
	vec3 grass = mix(orbit_grass_lo, orbit_grass_hi, smoothstep(0.3, 0.9, gl));
	grass *= 0.95 + 0.2 * (n2 - 0.45);
	vec3 urban = mix(mix(vec3(0.3, 0.27, 0.25), trash, 0.5), vec3(0.38, 0.44, 0.62), clean / land);  // [v1world] trashed streets -> clean blue-grey (was slate blue while dirty)
	urban *= 0.85 + 0.35 * step(0.5, fract(n2 * 9.0));  // block speckle
	vec3 ground = (dirt * junk + cleaned * clean + grass * green) / land;
	float cs = smoothstep(0.0, 0.4, city);
	ground = mix(ground, mix(urban, ground, 0.1 + 0.35 * gl), cs);
	// [water] The coastline: the blended share wobbled by a little noise so hex rims become shores.
	bool frozen = (bi == 5 || bi == 9) && orbit_land.a < 0.5;
	float wdirt = wdn.x / max(wdn.y, 1e-3);
	float pol = smoothstep(0.06, 0.8, wdirt);  // 0 clean .. 1 polluted; follows cleaning smoothly
	float cn = vnoise(wpos * 0.04) * 0.7 + vnoise(wpos * 0.1) * 0.3;
	// A hex only partly water (a small lake) gets a gentle bump at its centre (UV.x), so it shows as a
	// pond instead of vanishing below the shore line; all-water and all-land hexes are unchanged.
	float wv = wsh + (cn - 0.5) * 0.2 + 0.5 * water * (1.0 - water) * UV.x;
	float fwv = max(fwidth(wv), 1e-4);
	float wm = smoothstep(0.47 - fwv * 0.7, 0.47 + fwv * 0.7, wv);  // water mask
	float shallow = 1.0 - smoothstep(0.5, 0.9, wv);                 // 1 at the shore .. 0 open water
	// Slow swell: two drifting octaves, broad and soft (one draw at a distance).
	vec3 drift = vec3(0.9, 0.25, 0.6) * TIME;
	float sw = vnoise(wpos * 0.0065 + drift * 0.0065) * 0.6 + vnoise(wpos * 0.02 - drift * 0.012) * 0.4;
	vec3 sea_clean = mix(vec3(0.015, 0.19, 0.48), vec3(0.03, 0.26, 0.55), smoothstep(0.3, 0.7, n));  // rich blue: bright and a little green, or the warm haze greys it to lilac
	sea_clean = mix(sea_clean, vec3(0.04, 0.42, 0.5), smoothstep(0.15, 0.75, shallow));   // teal shallows
	sea_clean = mix(sea_clean, vec3(0.16, 0.6, 0.56), smoothstep(0.7, 1.0, shallow));     // light turquoise rim
	// [light] The art direction's ruling: dirty water is a cold grey-green (#4a5350), never khaki or olive (it was 0.12,0.13,0.09 to 0.17,0.16,0.1 with yellow silt).
	vec3 sea_dirty = mix(vec3(0.075, 0.09, 0.085), vec3(0.092, 0.107, 0.1), smoothstep(0.3, 0.7, n));
	sea_dirty = mix(sea_dirty, vec3(0.135, 0.155, 0.145), smoothstep(0.3, 1.0, shallow));  // paler grey-green shallows
	// Oily slicks: broken winding ribbons (one noise contour, patchy) and a few blots, darker,
	// drifting with the swell.
	float sl = vnoise(wpos * 0.011 + vec3(sw * 1.6) + drift * 0.004);
	float patchy = smoothstep(0.4, 0.65, vnoise(wpos * 0.017 - drift * 0.006));
	float slick = max((1.0 - smoothstep(0.0, 0.045, abs(sl - 0.55))) * patchy, smoothstep(0.68, 0.78, sl) * 0.7);
	slick *= (1.0 - shallow * 0.6);
	sea_dirty = mix(sea_dirty, vec3(0.05, 0.055, 0.05), slick * 0.75);
	vec3 sea = mix(sea_clean * orbit_sea, sea_dirty, pol);
	sea *= 0.9 + 0.2 * sw;
	float sea_r = mix(0.38, 0.48, pol) + (sw - 0.5) * 0.14 - slick * pol * 0.08;  // soft broad sheen (was 0.15: a hard dot)
	if (frozen) {
		sea = mix(sea, vec3(0.80, 0.88, 0.95), 0.6);
		sea_r = 0.55;
	}
	// The shore: a thin soft sand line on the land side (grimy while polluted), foam at the waterline.
	float fw_m = max(fwv * 1.4, 0.035);
	float sand = (1.0 - smoothstep(0.0, fw_m * 1.6, abs(wv - 0.47 + fw_m * 0.9))) * (frozen ? 0.0 : 1.0);
	float foam = (1.0 - smoothstep(0.0, fw_m, abs(wv - 0.47))) * (frozen ? 0.3 : 0.75);
	vec3 sand_col = mix(vec3(0.70, 0.64, 0.48), vec3(0.32, 0.29, 0.22), pol);
	vec3 foam_col = mix(vec3(0.86, 0.92, 0.90), vec3(0.50, 0.48, 0.36), pol);
	// Land inside a hex that has none of its own (the rim of an all-water hex): shore ground.
	ground = mix(sand_col * 0.9, ground, smoothstep(0.0, 0.12, 1.0 - water));
	ground = mix(ground, sand_col, sand * 0.6);
#ifdef CB_PATTERN
	if (cb_pattern > 0.0) {
		ground *= 1.0 + cb_pattern * (junk / land) * (0.16 - 0.32 * cb_hatch(wpos, normalize(wpos), 28.0));
	}
#endif
	vec3 col = mix(ground, sea, wm);
	col = mix(col, foam_col, foam * 0.55);

	// Big-hex outline: UV.x is 1 at the hex centre and 0 on its rim.
	float e = UV.x;
	float fw = max(fwidth(e), 1e-4);
	float line = 1.0 - smoothstep(0.0, fw * 1.6, e);
	float fade = 1.0 - smoothstep(0.35, 0.8, fw);  // gone when a hex is only a couple of pixels
	float lw = min(line * fade * outline * (1.0 - 0.6 * wm) * (1.0 + 1.4 * cs), 1.0);
	vec3 line_col = mix(col * 0.45, vec3(1.0, 0.72, 0.3), cs);
	line_col = mix(line_col, vec3(0.4, 0.95, 1.0), site);
	col = mix(col, line_col, lw);

	ALBEDO = col;
	ROUGHNESS = mix(0.92, sea_r, wm);
	SPECULAR = mix(0.3, 0.6, wm);
	// City lights (warm speckle) and hub sites (cyan) so both read from orbit.
	// [v6life] A trashed city is nearly dark; its lights come back with the cleaning, so the cleaned
	// district reads lit from far away at night (and greener by day, see `green`).
	float awake = clamp((clean + green) / land, 0.0, 1.0);
	float lights = cs * smoothstep(0.55, 0.7, n2 + 0.15 * n) * (1.0 - 0.35 * gl) * mix(0.25, 1.5, smoothstep(0.1, 0.8, awake));
	EMISSION = glow * (vec3(1.0, 0.68, 0.3) * (lights * 0.7 + cs * 0.04) + vec3(0.3, 0.9, 1.0) * site * 0.55);
}
