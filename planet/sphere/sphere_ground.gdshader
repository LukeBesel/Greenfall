shader_type spatial;
// [sgrid] Sphere ground (chunks and far shell). Each vertex carries its (noise-warped) owner cell
// in UV2.x; the per-cell state texture (SphereCells) gives junk left / state / biome, so cleaning
// a hex is one texel write and its border wanders. World-space triplanar texturing (works at any
// point of the sphere). Lifted from the orbit prototype's ground (planet/orbit/orbit_ground).

uniform sampler2D state_tex : filter_nearest;
uniform int state_w = 512;
uniform sampler2D tex_dirt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_rubble : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_clean : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tex_scale = 0.22;
// [v7planet] Per-planet ground colour (data/planets.json look.ground, PlanetCfg.look): multipliers on
// the trashed ground, the cleaned ground and the grass. 1 = as is (Verdance).
uniform vec3 tint_dirt = vec3(1.0);
uniform vec3 tint_clean = vec3(1.0);
uniform vec3 tint_grass = vec3(1.0);
// 1 on the far shell: coarser texture, no fine detail (it is only seen from far away).
uniform float far_shell = 0.0;
// [art3] Owner's world target (art/concept/world_target.jpg): dark, damp ground with puddles that
// mirror the sky, not pale dry dirt. 0 = dry (as before), 1 = after rain.
uniform float wetness = 0.85;
// Debug: tint each LOD (0 = off).
uniform float lod_tint = 0.0;
uniform vec3 lod_color = vec3(1.0);
// [v4world] The sky the far water mirrors (SphereWater.sync_sky feeds these, as for the lake surface).
uniform vec3 sky_zen : source_color = vec3(0.18, 0.38, 0.75);
uniform vec3 sky_hor : source_color = vec3(0.62, 0.66, 0.66);
uniform float sky_day = 1.0;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_col : source_color = vec3(1.0, 0.95, 0.85);
uniform float sun_vis = 1.0;
uniform vec3 moon_dir = vec3(0.0, -1.0, 0.0);  // [art1]
uniform float moon_vis = 0.0;
uniform float sky_low = 0.0;  // [water] 1 with the sun on the horizon (SphereWater.sky_params), as the lake surface

uniform float ripple_far = 250.0;  // [water] the lake surface's own (SphereWater sets both): where its fine waves and shore waves stop

// [water] The far water past the near ring is the lake surface (planet/sites/sphere_water.gdshader)
// drawn again: the same colours, depth ramp, waves, shore waves, scum, oil, foam and sky, from the
// same inputs (metres to land and the sea per vertex from sphere_chunk_job, the cell's junk), so
// the two meet without a seam. Keep these numbers and fragment()'s water branch in step with it.
const vec3 CLEAR_DEEP = vec3(0.01, 0.058, 0.07);
const vec3 CLEAR_SHALLOW = vec3(0.035, 0.165, 0.135);
const vec3 SEA_DEEP = vec3(0.004, 0.038, 0.082);
const vec3 SEA_SHALLOW = vec3(0.025, 0.155, 0.18);
const vec3 AQUA = vec3(0.06, 0.23, 0.2);
const vec3 SAND_BED = vec3(0.3, 0.28, 0.19);
const vec3 MURKY_DEEP = vec3(0.042, 0.047, 0.033);
const vec3 MURKY_SHALLOW = vec3(0.088, 0.086, 0.06);
const vec3 SCUM = vec3(0.17, 0.16, 0.1);
const vec3 WD[7] = vec3[](vec3(0.71, 0.12, 0.69), vec3(-0.35, 0.62, 0.70), vec3(0.88, -0.45, 0.15),
	vec3(-0.6, -0.5, 0.62), vec3(0.2, 0.93, -0.3), vec3(0.55, 0.4, -0.73), vec3(-0.82, 0.21, -0.53));
const float WK[7] = float[](0.698132, 1.102313, 1.847996, 2.991993, 4.833219, 7.570103, 11.855067);
const float WSP[7] = float[](3.746661, 2.981677, 2.302834, 1.809809, 1.423950, 1.137790, 0.909203);
const float WS[7] = float[](0.05, 0.05, 0.045, 0.04, 0.035, 0.028, 0.02);
const vec3 SWD0 = vec3(0.62, -0.2, 0.76);
const vec3 SWD1 = vec3(0.12, 0.66, -0.74);
const float SWK0 = 0.261799;
const float SWK1 = 0.418879;
const float SWW0 = 0.785398;
const float SWW1 = 1.047198;
// [water] SphereWater._shore_col: depth (COLOR.g) ramps over SHORE_DEEP_M metres from land, the
// metres themselves (COLOR.b) are counted to SHORE_B_M.
const float SHORE_DEEP_M = 22.0;
const float SHORE_B_M = 32.0;
// [water] The waterline in `wet` units (UV2.y): the bank drops 0.6 m over wet 0.55..0.85
// (sphere_chunk_job) and meets the lake surface (SphereWater.BELOW_LAND under the land) about here.
const float WL = 0.68;
const float WATER_DROP = 0.6;  // SphereTerrain.water_drop
const float BELOW_LAND = 0.25;  // SphereWater.BELOW_LAND

varying vec4 st;
varying vec3 wpos;
varying vec3 wnrm;
varying float wet;
varying float verd;  // [v6life] how green a clean cell is (state_tex R on clean land; junk left on junk and water)
// [water] The lake surface's vertex colour, rebuilt from the metres to land: r shore, g depth,
// b metres (SphereWater._shore_col); and the sea (its `sea`), per vertex.
varying float w_shore;
varying float w_deep;
varying float w_land;
varying float w_sea;

void vertex() {
	int idx = int(UV2.x + 0.5);
	st = texelFetch(state_tex, ivec2(idx % state_w, idx / state_w), 0);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// [water] UV2.y: wetness + 1024 x metres to land (255 steps to SHORE_B_M) + 262144 x sea (x 15),
	// whole numbers (SphereChunkJob._vertex), unpacked here before they are interpolated.
	float y = UV2.y;
	float hi = floor(y * (1.0 / 1024.0));
	wet = (y - hi * 1024.0) * 0.001;
	float sq = floor(hi * (1.0 / 256.0));
	w_land = (hi - sq * 256.0) * (SHORE_B_M / 255.0);
	w_sea = sq * (1.0 / 15.0);
	w_shore = 1.0 - smoothstep(0.0, 4.5, w_land);
	w_deep = smoothstep(1.5, SHORE_DEEP_M, w_land);
	// [v6life] Split R per vertex (junk on junk and water cells, green on clean ones), so the two
	// never blend into each other across a cell border.
	float s_id = floor(st.g * 255.0 / 36.0 + 0.5);
	bool junky = s_id < 0.5 || s_id > 4.5;
	verd = junky ? 0.0 : st.r;
	st.r = junky ? st.r : 0.0;
}

// [water] The lake surface's value noise (sphere_water.gdshader hash3 / vnoise), so the far
// water's scum, oil, chop and foam are the same patterns.
float whash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.11, 0.17, 0.13));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float wnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(whash3(i), whash3(i + vec3(1, 0, 0)), f.x), mix(whash3(i + vec3(0, 1, 0)), whash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(whash3(i + vec3(0, 0, 1)), whash3(i + vec3(1, 0, 1)), f.x), mix(whash3(i + vec3(0, 1, 1)), whash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// [v6life] The grass mask: integer-hash value noise, the same on the CPU (CellVerdure.mask), so
// the tufts stand in the green patches.
float vhash(ivec3 c) {
	uint h = (uint(c.x + 4096) * 73856093u) ^ (uint(c.y + 4096) * 19349663u) ^ (uint(c.z + 4096) * 83492791u);
	h ^= h >> 13u;
	h *= 1274126177u;
	h ^= h >> 16u;
	return float(h & 0xffffu) / 65535.0;
}

float vnoise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	ivec3 c = ivec3(i);
	float a = mix(mix(vhash(c), vhash(c + ivec3(1, 0, 0)), f.x), mix(vhash(c + ivec3(0, 1, 0)), vhash(c + ivec3(1, 1, 0)), f.x), f.y);
	float b = mix(mix(vhash(c + ivec3(0, 0, 1)), vhash(c + ivec3(1, 0, 1)), f.x), mix(vhash(c + ivec3(0, 1, 1)), vhash(c + ivec3(1, 1, 1)), f.x), f.y);
	return mix(a, b, f.z);
}

float verd_mask(vec3 p) {
	return vnoise3(p * 0.11) * 0.7 + vnoise3(p * 0.47) * 0.3;
}

vec3 tri(sampler2D t, vec3 p, vec3 w) {
	return texture(t, p.yz).rgb * w.x + texture(t, p.xz).rgb * w.y + texture(t, p.xy).rgb * w.z;
}

void fragment() {
	vec3 w = pow(abs(wnrm), vec3(4.0));
	w /= dot(w, vec3(1.0));
	float sc = mix(tex_scale, tex_scale * 0.02, far_shell);
	vec3 p = wpos * sc;
	float junk = st.r;
	float state = floor(st.g * 255.0 / 36.0 + 0.5);
	float biome = floor(st.b * 255.0 / 17.0 + 0.5);
	float n = dot(tri(tex_rubble, wpos * mix(0.031, 0.002, far_shell), w), vec3(0.33));
	float dirty = smoothstep(0.38, 0.62, junk + (n - 0.45) * 0.7);
	vec3 dirt = mix(tri(tex_dirt, p, w), tri(tex_rubble, p * 1.3, w), 0.55) * vec3(0.6, 0.53, 0.46);  // [v1world] grimier (was 0.78, 0.7, 0.62): trashed ground reads dark, as on the flat field
	float grain = dot(dirt, vec3(0.333));  // [water] pebble detail for the beach (before the far trash mottling)
	// [v1world] Past the litter carpet's reach the junk ground still reads as trash: bags, rust and
	// paper mottled from the rubble texture (mipmapped, so stable far off), fading in with distance.
	float far_k = far_shell > 0.5 ? 1.0 : smoothstep(45.0, 95.0, length(VERTEX));
	float tl = dot(tri(tex_rubble, wpos * 0.09, w), vec3(0.333));
	float tl2 = dot(tri(tex_rubble, wpos * 0.23 + 3.7, w), vec3(0.333));
	vec3 trash = mix(vec3(0.07, 0.07, 0.08), vec3(0.4, 0.31, 0.22), smoothstep(0.3, 0.46, tl));
	trash = mix(trash, vec3(0.74, 0.7, 0.6), smoothstep(0.52, 0.62, tl2) * 0.85);
	dirt = mix(dirt, trash, far_k * 0.7) * tint_dirt;
	vec3 clean = tri(tex_clean, p, w) * vec3(0.95, 0.93, 0.9) * tint_clean;
	vec3 grass = tri(tex_grass, p * 0.8, w) * vec3(0.85, 1.0, 0.8) * tint_grass;
	float green = smoothstep(1.5, 2.5, state + (n - 0.45));
	// [v6life] Clean ground greens over time (plants/cell_verdure.gd): grass creeps in from patches
	// (a soft low-frequency mask, finer breakup near), thin and yellow-green at its edge, with moss
	// darkening the soil just ahead of it. The tufts and flowers are CellVerdure's.
	float gcov = 0.0;
	vec3 gcol = grass;
	if (verd > 0.004) {
		float dist = length(VERTEX);
		float near_k = 1.0 - smoothstep(110.0, 200.0, dist);
		float m = verd_mask(wpos);
		float k = verd * 1.5 - 0.05 - m;
		gcov = mix(smoothstep(0.2, 0.75, verd * 1.5 - 0.05), smoothstep(-0.03, 0.09, k), near_k);
		// Our own greens over the grass texture's light and dark (the texture itself is a dry yellow).
		float gl = dot(grass, vec3(0.3, 0.5, 0.2));
		float lush = smoothstep(0.02, 0.3, k) * smoothstep(0.3, 0.9, verd);
		// [light] The closed sward is a mid green (0.11, 0.27, 0.07 read as a dark olive floor under lime tufts).
		gcol = mix(vec3(0.27, 0.33, 0.12), vec3(0.15, 0.25, 0.07), lush) * (0.35 + 1.6 * gl) * (0.8 + 0.5 * n) * tint_grass;
		// [v7look] Break the lawn up (it rendered as one flat lime carpet, which the owner has rejected
		// before): darker clumps and sunlit dry tips at two scales, a little warmer where it is thin.
		float clump = vnoise3(wpos * 1.9) * 0.6 + vnoise3(wpos * 5.3) * 0.4;
		float fine = vnoise3(wpos * 13.0);
		gcol *= mix(0.55, 1.15, clump) * mix(0.85, 1.08, fine) * 0.9;
		gcol = mix(gcol, gcol * vec3(1.3, 1.12, 0.62), smoothstep(0.55, 0.85, clump) * (1.0 - lush * 0.3));
		clean = mix(clean, clean * vec3(0.78, 0.86, 0.7), smoothstep(-0.25, 0.0, k) * (1.0 - gcov) * 0.7);
		// [art7] The first comers, ahead of the grass edge: moss along wandering cracks and in the damp
		// hollows (where the mask is low, the same spots the grass reaches first). Near only.
		// [light] The cracks are thin and broken (they drew as a net of dark worms across clean ground).
		float crack = (1.0 - smoothstep(0.004, 0.022, abs(vnoise3(wpos * 0.8 + 7.3) - 0.5))) * smoothstep(0.35, 0.7, vnoise3(wpos * 0.31 + 2.0));
		float damp = (1.0 - smoothstep(0.25, 0.5, m)) * smoothstep(0.45, 0.75, clump);
		float pion = smoothstep(-0.6, -0.12, k) * smoothstep(0.0, 0.06, verd) * (1.0 - gcov) * near_k;
		clean = mix(clean, vec3(0.17, 0.25, 0.08) * (0.6 + 0.9 * fine) * tint_grass, max(crack, damp * 0.75) * pion * 0.85);  // [light] moss green (it read as oil stains)
		// [art7] Under the grass clumps the sward is deep and shaded, not lime: the plants of the flora
		// kit carry the light greens. Far off, where no plants are drawn, the land that would carry
		// bushes and trees darkens in crown-sized blots, so a restored district reads wooded from afar.
		gcol *= mix(1.0, 0.9, near_k * smoothstep(0.1, 0.5, k));
		float wood = smoothstep(0.5, 1.0, k) * smoothstep(60.0, 110.0, dist);
		float crown = smoothstep(0.48, 0.66, vnoise3(wpos * 0.19 + 3.1) * 0.7 + vnoise3(wpos * 0.53) * 0.3);
		gcol = mix(gcol, gcol * vec3(0.5, 0.62, 0.48), wood * crown * 0.8);
	}
	green = max(green, gcov);
	vec3 col = mix(mix(clean, gcol, green), dirt, dirty);
	// Biome tints (frost, dust, marsh) so regions read from orbit.
	if (abs(biome - 5.0) < 0.5) col = mix(col, vec3(0.86, 0.9, 0.95), 0.55);
	else if (abs(biome - 4.0) < 0.5) col *= vec3(1.12, 0.98, 0.8);
	else if (abs(biome - 3.0) < 0.5) col *= vec3(0.85, 0.95, 0.8);
	float water = far_shell > 0.5 ? step(4.5, state) : smoothstep(0.45, 0.8, wet);  // [v1world] chunks: smooth wetness (UV2.y), not the warped owner's state
	// [art3] (moved up: the shore's patches use it too) world-space noise for damp patches and puddles.
	float pn = vnoise3(wpos * 0.31) * 0.6 + vnoise3(wpos * 1.17 + 9.0) * 0.4;
	vec3 up = normalize(wpos);
	vec3 vw = normalize(CAMERA_POSITION_WORLD - wpos);
	// [water] How polluted this shore or lake is: junk left on the cell (0 on clean land). Water cells
	// carry their lake's junk, so the waterline also picks up the lake's own state.
	float pol = smoothstep(0.12, 0.5, junk);
	vec3 sheen = vec3(0.0);
	float film = 0.0;
	if (far_shell < 0.5 && wet > 0.004) {
		// [water] The shore from the land side (owner: banks were only darker mud). u: how far up the
		// beach, in wet units (0 the waterline, ~0.1 a metre up), its edges wandering with the noise.
		float u = WL - wet + (pn - 0.5) * 0.07;
		// The swash: a wet film runs up the beach and draws back over ~7 s, out of step along the
		// shore; the sand it leaves stays dark a moment longer. Polluted water is sluggish.
		float ph = TIME * 0.9 + dot(wpos, vec3(0.11, 0.07, 0.13)) + n * 5.0;
		float reach = mix(0.03, 0.14, 0.5 + 0.5 * sin(ph)) * mix(1.0, 0.55, pol);
		float lag = mix(0.03, 0.14, 0.5 + 0.5 * sin(ph - 1.1)) * mix(1.0, 0.55, pol);
		film = (1.0 - smoothstep(reach - 0.025, reach + 0.01, u)) * smoothstep(-0.05, 0.0, u);
		float damp_s = 1.0 - smoothstep(max(reach, lag) - 0.01, max(reach, lag) + 0.07, u);
		float sand_k = (1.0 - smoothstep(0.32, 0.5, u + (pn - 0.5) * 0.14)) * smoothstep(-0.03, 0.0, u);
		// Clean shore: light sand and fine gravel (the pebbles from the rocks texture), dark and damp
		// where the water reaches, a hint of green at the top as the land greens.
		vec3 sand = vec3(0.46, 0.4, 0.3) * mix(0.62, 1.12, smoothstep(0.12, 0.34, grain)) * tint_clean;
		sand = mix(sand, sand * vec3(0.42, 0.42, 0.42), damp_s);
		sand = mix(sand, sand * vec3(0.7, 0.72, 0.75), film);
		float fringe = smoothstep(0.26, 0.42, u) * clamp(max(verd * 1.6, green), 0.0, 1.0);
		sand = mix(sand, mix(sand, vec3(0.2, 0.27, 0.1) * tint_grass, 0.55), fringe);
		// Polluted shore: dead grey ground, greyish scum crusted on the wet mud and a dark oily line
		// left where the water reaches highest.
		float lum = dot(col, vec3(0.3, 0.5, 0.2));
		vec3 dead = vec3(lum * 0.85 + 0.05) * vec3(0.98, 0.97, 0.93);
		vec3 mud = dirt * vec3(0.5, 0.46, 0.42);
		float scum = smoothstep(0.42, 0.62, pn) * (1.0 - smoothstep(0.0, 0.2, u - 0.04)) * smoothstep(-0.02, 0.02, u);
		float tide = 1.0 - smoothstep(0.012, 0.035, abs(u - 0.135 - (pn - 0.5) * 0.04));
		vec3 foul = mix(dead, mud, damp_s);
		foul = mix(foul, vec3(0.25, 0.245, 0.22), scum * 0.7);
		foul = mix(foul, vec3(0.03, 0.028, 0.022), max(tide * 0.9, film * 0.55));
		col = mix(col, mix(sand, foul, pol), sand_k);
		// Under the water: wet sand through clean shallows, dark silt under murky water.
		float bed = smoothstep(0.0, -0.06, u);
		vec3 bed_c = mix(sand * vec3(0.5, 0.52, 0.5), mud * 0.7 + vec3(0.01, 0.015, 0.012), pol);
		col = mix(col, bed_c, bed);
		// The film mirrors a little sky (our own, as the water: the renderer's reflection read as a
		// white strip on opengl3); oily film less and browner.
		float fr = 0.04 + 0.96 * pow(1.0 - clamp(dot(up, vw), 0.0, 1.0), 5.0);
		vec3 sky_f = mix(sky_hor, sky_zen, 0.35);
		sheen = sky_f * min(fr, 0.5) * film * (1.0 - bed) * mix(0.42, 0.2, pol) * mix(vec3(1.0), vec3(0.9, 0.8, 0.62), pol) * mix(1.5, 1.0, sky_day);
	}
	// [v3city] Open water past the near ring, where SphereWater lays no lake surface (QA: the far
	// lake read as a flat grey plane). Near the camera the lake surface covers it.
	// [water] Full water by 60 m: the near ring ends 61..80 m round the camera (cells within 70 m,
	// 10 m hexes), so at its edge the ground under the see-through lake is water, not the bed.
	float open_k = far_shell > 0.5 ? 1.0 : smoothstep(38.0, 60.0, length(VERTEX));
	// [water] Its edge sits on the waterline (it faded over most of the bank).
	float ow = (far_shell > 0.5 ? water : smoothstep(WL - 0.06, WL + 0.03, wet)) * open_k;
	// [water] The far water is the lake surface (sphere_water.gdshader's fragment, line for line, with
	// its vertex colour rebuilt from the metres to land and its `sea` per vertex), so there is no seam
	// where the near lakes end. Two additions, for the distance only: each wave fades once it is a
	// few pixels long (it shimmered as moire) and the slope it took widens the sun's glitter and
	// lowers the grazing mirror instead (the far lake read as a pale slab).
	vec3 wem = vec3(0.0);
	vec3 wn = up;
	float fp = max(length(dFdx(wpos)), length(dFdy(wpos)));  // metres per pixel (outside the branch: derivatives)
	if (ow > 0.001) {
		float c = clamp(1.0 - junk, 0.0, 1.0);  // as SphereWater._tint
		float s = clamp(w_sea, 0.0, 1.0);
		float calm = 1.0 - c;
		float shore = w_shore;
		float deep = w_deep;
		float land_m = w_land;
		// Where the view ray meets the lake surface: it lies over this bed (the bank drop less
		// BELOW_LAND), so the patterns line up with the near lake's at the ring's edge.
		float dh = WATER_DROP * smoothstep(0.55, 0.85, wet) - BELOW_LAND;
		vec3 wp = wpos + vw * (dh / max(dot(vw, up), 0.05));
		float cam_d = length(CAMERA_POSITION_WORLD - wp);
		float fine = 1.0 - smoothstep(ripple_far * 0.6, ripple_far, cam_d);
		// wave_grad, each wave faded as it gets under a few pixels (its slope counted in `lost`).
		vec3 g = vec3(0.0);
		float lost = 0.0;
		float slow = mix(1.0, 0.45, calm);
		for (int i = 0; i < 7; i++) {
			float a = i < 4 ? WS[i] * mix(1.0, i < 3 ? 0.6 : 0.2, calm) * (i < 2 ? mix(0.65, 1.0, s) : 1.0) : WS[i] * mix(1.0, 0.2, calm) * fine;
			float keep = 1.0 - smoothstep(0.5, 1.3, fp * WK[i]);
			float wph = dot(wp, WD[i]) * WK[i] - TIME * WSP[i] * slow * WK[i] + float(i) * 1.7;
			g += WD[i] * a * keep * cos(wph);
			lost += a * a * (1.0 - keep * keep);
		}
		if (s > 0.01) {
			float sa = s * mix(1.0, 0.5, calm);
			g += SWD0 * (0.075 * sa) * cos(dot(wp, SWD0) * SWK0 - TIME * SWW0 * slow);
			g += SWD1 * (0.055 * sa) * cos(dot(wp, SWD1) * SWK1 - TIME * SWW1 * slow + 2.3);
		}
		vec3 tx = normalize(cross(up, vec3(0.0, 0.0, 1.0) + up.yzx * 0.1));
		vec3 tz = cross(tx, up);
		if (fine > 0.0) {
			float qs = mix(1.1, 0.8, s);
			float ca = mix(0.08, 0.3, c) * fine;
			float keep_c = 1.0 - smoothstep(0.5, 1.3, fp * qs * 6.0);
			vec3 q = wp * qs + vec3(TIME * 0.21, TIME * 0.17, -TIME * 0.19);
			if (keep_c > 0.0) {
				float n0 = wnoise(q);
				g += (tx * (wnoise(q + tx * 0.35) - n0) + tz * (wnoise(q + tz * 0.35) - n0)) * ca * keep_c;
			}
			lost += ca * ca * 0.02 * (1.0 - keep_c * keep_c);
		}
		g -= up * dot(g, up);
		vec3 nw = normalize(up - g);
		wn = nw;
		float sl = sqrt(lost * 0.5);  // rms slope filtered away
		float ndv = clamp(dot(nw, vw) + sl * 1.5, 0.0, 1.0);
		float fres = 0.02 + 0.98 * pow(1.0 - ndv, 5.0);
		// Waves lapping in (the lake surface's, on the same metres to land).
		float lap = 0.0;
		float trough = 0.0;
		float lap_foam = 0.0;
		float swash = 0.0;
		float lap_far = 1.0 - smoothstep(ripple_far * 0.9, ripple_far * 1.5, cam_d);
		float reach = mix(5.5, 15.0, s);
		if (lap_far > 0.0 && land_m < reach + 2.0) {
			float spacing = mix(2.4, 6.0, s);
			float period = mix(5.0, 7.5, s);
			float wob = wnoise(wp * mix(0.2, 0.09, s) + vec3(0.0, TIME * 0.015, 0.0));
			float dist = land_m + (wob - 0.5) * mix(1.8, 4.0, s);
			float ph = dist / spacing + TIME / period;
			float ln = floor(ph);
			float lw = ph - ln;
			float r = whash3(vec3(ln * 1.37, 4.1, ln * 0.71));
			float seg = wnoise(wp * mix(0.42, 0.2, s) + vec3(r * 31.0, ln * 5.3, TIME * 0.02));
			float brk = smoothstep(0.28, 0.62, seg) * mix(0.4, 1.0, r);
			float crest = smoothstep(0.0, 0.07, lw) * (1.0 - smoothstep(0.07, 0.5, lw));
			float edge = smoothstep(0.0, 0.025, lw) * (1.0 - smoothstep(0.025, 0.08, lw));
			float grow = 1.0 - smoothstep(reach * 0.4, reach, dist);
			float amp = mix(0.3, 1.0, c) * lap_far;
			lap = crest * brk * grow * amp;
			trough = smoothstep(0.4, 0.62, lw) * (1.0 - smoothstep(0.62, 0.95, lw)) * brk * grow * amp;
			float fbits = smoothstep(0.3, 0.7, wnoise(wp * 2.1 + vec3(ln * 3.1, 0.0, TIME * 0.05)));
			lap_foam = edge * brk * (1.0 - smoothstep(1.2, mix(3.2, 6.0, s), dist)) * mix(0.5, 1.0, fbits) * amp;
			swash = (1.0 - smoothstep(0.8, mix(2.6, 3.8, s), dist)) * (0.3 + 0.7 * exp(-lw * 3.0)) * amp;
		}
		// Body: shallow -> deep, murky -> clear, the ocean bluer; clean shallows over the light bed.
		vec3 cl_sh = mix(CLEAR_SHALLOW, SEA_SHALLOW, s);
		vec3 cl_dp = mix(CLEAR_DEEP, SEA_DEEP, s);
		float bed = (1.0 - smoothstep(0.8, mix(5.0, 9.0, s), land_m)) * c;
		cl_sh = mix(cl_sh, AQUA, bed * 0.6);
		cl_sh = mix(cl_sh, SAND_BED, (1.0 - smoothstep(0.6, 2.4, land_m)) * c * 0.3);
		vec3 shallow = mix(MURKY_SHALLOW, cl_sh, c);
		vec3 deep_c = mix(MURKY_DEEP, cl_dp, c);
		vec3 wcol = mix(shallow, deep_c, smoothstep(0.0, 1.0, deep));
		wcol += vec3(0.045, 0.065, 0.065) * lap * c;
		// Polluted: drifting yellowed scum and an oily film.
		float scum = 0.0;
		float oil = 0.0;
		if (c < 0.999) {
			float sn = wnoise(wp * 0.55 + vec3(TIME * 0.025, 0.0, TIME * 0.018));
			if (fine > 0.0) {
				sn += (wnoise(wp * 1.9 - vec3(0.0, TIME * 0.04, 0.0)) - 0.5) * 0.25 * fine;
			}
			scum = smoothstep(0.55, 0.8, sn) * (1.0 - c);
			wcol = mix(wcol, SCUM, scum * 0.55);
			if (lap_far > 0.0) {
				oil = smoothstep(0.35, 0.7, wnoise(wp * 0.21 + vec3(-TIME * 0.012, TIME * 0.01, 0.0))) * (1.0 - scum) * (1.0 - c) * lap_far;
			}
		}
		float fn = wnoise(wp * 1.7 + vec3(0.0, TIME * 0.25, 0.0));
		float foam = smoothstep(0.62, 0.95, shore + (fn - 0.5) * 0.35 + 0.06 * sin(TIME * 1.3 + dot(wp, vec3(0.4, 0.3, 0.5))) + swash * 0.05);
		foam = max(foam * mix(0.62, 0.6, c), lap_foam * 0.65);
		vec3 foam_c = mix(vec3(0.5, 0.47, 0.34), vec3(0.8, 0.86, 0.85), c);
		// The sky in the water: greyed and yellowed on stagnant water, faint oil bands at grazing angles.
		vec3 rv = reflect(-vw, nw);
		float el = clamp(dot(rv, up) + sl * 2.0, 0.0, 1.0);
		vec3 sky = mix(sky_hor, sky_zen, mix(0.3, 0.05, sky_low) + mix(0.7, 0.95, sky_low) * smoothstep(0.0, 0.45, el));
		vec3 dull = vec3(dot(sky, vec3(0.3, 0.5, 0.2))) * vec3(0.95, 0.98, 0.84);
		sky = mix(mix(sky, dull, 0.5), sky, c);
		if (oil > 0.001) {
			float gz = 1.0 - clamp(dot(up, vw), 0.0, 1.0);
			float hue = wnoise(wp * 0.32 + vec3(TIME * 0.02, 0.0, 0.0)) * 1.3 + gz * 0.7;
			vec3 film_c = 0.5 + 0.5 * cos(6.2832 * (hue + vec3(0.0, 0.33, 0.67)));
			sky *= mix(vec3(1.0), film_c * 1.3 + 0.35, oil * smoothstep(0.4, 0.92, gz) * 0.3);
		}
		float mirror = mix(0.5, mix(0.72, 0.82, s), c) * (1.0 - scum * 0.6);
		float shine = (1.0 + lap * 0.9 + swash * 0.35 * mix(0.4, 1.0, c)) * (1.0 - trough * 0.15);
		wem = sky * min(fres * shine, mix(0.9, mix(0.8, 0.88, sky_low), sky_day)) * mirror * (1.0 - foam * 0.8) * mix(1.5, 1.0, sky_day);
		vec3 hv = normalize(sun_dir + vw);
		float nh = clamp(dot(nw, hv), 0.0, 1.0);
		float es = mix(140.0, 600.0, c);
		float ee = 1.0 / (1.0 / es + lost * 0.5);  // a wider, dimmer glitter path where waves were filtered
		float glint = pow(nh, ee) * mix(0.06, 4.0, c * c) * (ee / es) + pow(nh, 60.0) * mix(0.03, 0.12, c);
		wem += sun_col * glint * sun_vis * (1.0 - foam) * (1.0 - scum);
		wem += mix(sky_hor, sky_zen, 0.5) * 0.3 * (1.0 - sky_day) * (1.0 - foam);  // [art1]
		if (moon_vis > 0.001) {
			float nm = clamp(dot(nw, normalize(moon_dir + vw)), 0.0, 1.0);
			wem += vec3(0.62, 0.72, 1.0) * (pow(nm, mix(90.0, 260.0, c)) * mix(0.35, 1.3, c) + pow(nm, 24.0) * 0.05) * moon_vis * (1.0 - foam);
		}
		col = mix(col, mix(wcol, foam_c, foam), ow);
	}
	// [art3] Damp patches and standing puddles on level ground (world-space noise, so they stay put
	// and cross cell borders): damp ground is darker and a little glossy, a puddle is a dark mirror.
	// Grass drinks them; the far shell only gets the darkening.
	float level = smoothstep(0.985, 0.998, dot(wnrm, normalize(wpos)));
	float soak = wetness * (1.0 - green * 0.8) * (1.0 - water);
	float damp = smoothstep(0.3, 0.56, pn) * soak;
	float puddle = smoothstep(0.6, 0.64, pn) * soak * level * (1.0 - far_shell);
	col *= mix(1.0, 0.66, wetness * (1.0 - green * 0.6) * (1.0 - water) * 0.6);  // the whole ground sits darker
	col *= mix(1.0, 0.7, damp);
	col = mix(col, col * 0.4 + vec3(0.004, 0.006, 0.008), puddle);
	col = mix(col, col * lod_color, lod_tint);
	ALBEDO = col;
	ROUGHNESS = mix(mix(mix(0.95, 0.6, water), 1.0, ow), 0.5, damp * (1.0 - ow));  // [v1world] was 0.12 / 0.6: glossy banks mirrored the sky as a white strip
	ROUGHNESS = mix(ROUGHNESS, 0.05, puddle);
	ROUGHNESS = mix(ROUGHNESS, 0.5, film * (1.0 - ow) * 0.6);  // [water] the swash film
	SPECULAR = mix(mix(mix(0.35, 0.4, water), 0.0, ow), 0.6, puddle);  // [v4world] open water: the sky is our own (wem)
	EMISSION = wem * ow + sheen * (1.0 - ow);
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(wn, 0.0)).xyz, ow));  // [water] lit as the lake surface: its waves, round the true up
}
