shader_type spatial;
// [sgrid] Sphere ground (chunks and far shell). Each vertex carries its (noise-warped) owner cell
// in UV2.x; the per-cell state texture (SphereCells) gives junk left / state / biome, so cleaning
// a hex is one texel write and its border wanders. World-space triplanar texturing (works at any
// point of the sphere). Lifted from the orbit prototype's ground (planet/orbit/orbit_ground).

#ifdef CB_PATTERN  // art/hatch.gd
#include "res://art/shaders/cb_hatch.gdshaderinc"
#endif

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
// [planet-world] Far trash from the air (dark bags, the common stuff, pale paper) and how white the
// frost biome lies over the ground; per planet, data/planets/<id>/planet.json look.ground.
uniform vec3 far_dark = vec3(0.07, 0.07, 0.08);
uniform vec3 far_mid = vec3(0.4, 0.31, 0.22);
uniform vec3 far_pale = vec3(0.6, 0.56, 0.48);
uniform float frost_cover = 0.55;
// More of a planet's own ground, off by default. Patches on trashed ground (rgb as drawn, a = strength):
// `drift` lies in pale wind-combed streaks (ash, snow, sand), `stain` in dark blots and round every
// base (soot). Clean ground: the first comers' colour (moss on Verdance) and a second plant in
// thickets of the sward (a = its share).
uniform vec4 ground_drift = vec4(0.0);
uniform vec4 ground_stain = vec4(0.0);
uniform vec3 moss_col = vec3(0.17, 0.25, 0.08);
uniform vec4 ground_scrub = vec4(0.0);
uniform float ice = 0.0;  // 1: open water is a sheet of pale ice (Rime)
uniform sampler2D tex_paving : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool town_paving = false;
// Garden Row's old service road. Great-circle normal and globe radius (zero
// disables it), then the section's midpoint direction and cosine of half its arc.
uniform vec4 service_lane = vec4(0.0);
uniform vec4 service_span = vec4(0.0);
// Wend Bridge, measured in world metres. W holds half span, run-out
// and half width. A zero span leaves the ground alone on other worlds.
uniform vec4 wend_center = vec4(0.0);
uniform vec4 wend_axis = vec4(0.0);
uniform vec4 wend_side = vec4(0.0);
uniform vec4 wend_bay = vec4(0.0); // control bay centre from west end, half size
uniform bool wend_fixed = false;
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

// [water] The lake surface's colours and long waves (planet/sites/sphere_water.gdshader, as on the
// water/surface branch): the far water past the near ring uses the same numbers, so the two meet
// without a seam. Keep them in step.
const vec3 CLEAR_DEEP = vec3(0.008, 0.052, 0.06);
const vec3 CLEAR_SHALLOW = vec3(0.035, 0.165, 0.135);
const vec3 SEA_DEEP = vec3(0.004, 0.038, 0.082);
const vec3 SEA_SHALLOW = vec3(0.025, 0.155, 0.18);
const vec3 MURKY_DEEP = vec3(0.024, 0.038, 0.054);  // [first-hour] slate, as sphere_water.gdshader
const vec3 MURKY_SHALLOW = vec3(0.058, 0.076, 0.084);
const vec3 SCUM = vec3(0.14, 0.15, 0.14);
// [water] The waterline in `wet` units (UV2.y): the bank drops 0.6 m over wet 0.55..0.85
// (sphere_chunk_job) and meets the lake surface (SphereWater.BELOW_LAND under the land) about here.
const float WL = 0.68;

// [fx] The clean trail (art/clean_trail.gd): a map round Lumi, 1 where junk was taken; and the
// wipe of a hex that just counted as clean. trail_size 0 = no map (the look before).
uniform sampler2D trail_tex : filter_linear, repeat_disable, hint_default_black;
uniform vec3 trail_ax = vec3(1.0, 0.0, 0.0);
uniform vec3 trail_az = vec3(0.0, 0.0, 1.0);
uniform vec3 trail_dir = vec3(0.0, 1.0, 0.0);
uniform float trail_size = 0.0;
uniform float reveal_cell = -1.0;
uniform vec3 reveal_from = vec3(0.0);
uniform float reveal_r = 0.0;
uniform float reveal_edge = 1.6;
varying float rev;
varying vec4 st;
varying vec3 wpos;
varying vec3 wnrm;
varying float wet;
varying float in_town;
varying vec3 region;  // frost, dust, marsh: how much of each
varying float trashy;  // 1 on a cell that still has trash to clear, 0 on every other
varying float verd;  // [v6life] how green a clean cell is (state_tex R on clean land; junk left on junk and water)

void vertex() {
	int idx = int(UV2.x + 0.5);
	st = texelFetch(state_tex, ivec2(idx % state_w, idx / state_w), 0);
	// Read F_SITE before interpolation. A saved level or hub shares this byte.
	in_town = mod(floor(st.a * 255.0 + 0.5), 2.0);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wet = UV2.y;
	// Blend the tints, not the biome's number: between a 3 and a 7 the number passes 5, and that drew
	// a white frost line round every shore of Tidewell.
	float b_id = floor(st.b * 255.0 / 17.0 + 0.5);
	region = vec3(b_id == 5.0 ? 1.0 : 0.0, b_id == 4.0 ? 1.0 : 0.0, b_id == 3.0 ? 1.0 : 0.0);
	rev = abs(float(idx) - reveal_cell) < 0.5 ? 1.0 : 0.0;
	// [v6life] Split R per vertex (junk on junk and water cells, green on clean ones), so the two
	// never blend into each other across a cell border.
	float s_id = floor(st.g * 255.0 / 36.0 + 0.5);
	bool junky = s_id < 0.5 || s_id > 4.5;
	verd = junky ? 0.0 : st.r;
	trashy = s_id < 0.5 ? 1.0 : 0.0;
	st.r = junky ? st.r : 0.0;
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
	// A side that hardly faces this way is not read at all: on level ground that is often two of the three.
	vec3 dx = dFdx(p);
	vec3 dy = dFdy(p);
	vec3 c = vec3(0.0);
	if (w.x > 0.0) c += textureGrad(t, p.yz, dx.yz, dy.yz).rgb * w.x;
	if (w.y > 0.0) c += textureGrad(t, p.xz, dx.xz, dy.xz).rgb * w.y;
	if (w.z > 0.0) c += textureGrad(t, p.xy, dx.xy, dy.xy).rgb * w.z;
	return c;
}

// A second frame, turned against the planet's axes (a plain rotation). A texture laid in both frames
// meets itself again only after hundreds of metres, so no row of the same stones runs to the horizon.
const mat3 TURN = mat3(vec3(0.419253, 0.717928, -0.555704), vec3(-0.495347, 0.693851, 0.522687), vec3(0.760828, 0.056128, 0.646522));

void fragment() {
	vec3 w = pow(abs(wnrm), vec3(4.0));
	w = max(w / dot(w, vec3(1.0)) - 0.04, 0.0);  // the last few percent of a side go to nothing (tri skips it)
	w /= dot(w, vec3(1.0));
	vec3 tpos = TURN * wpos;
	vec3 tw = pow(abs(TURN * wnrm), vec3(4.0));
	tw = max(tw / dot(tw, vec3(1.0)) - 0.04, 0.0);
	tw /= dot(tw, vec3(1.0));
	// The land changes slowly from place to place: 0 worn and dark, 1 dusty and pale (80 m and 20 m).
	float drifts = vnoise3(wpos * 0.049 + 4.0);
	float wide = vnoise3(wpos * 0.0127 + 21.0);
	float land = smoothstep(0.28, 0.72, wide * 0.64 + drifts * 0.36);
	vec3 bend = vec3(drifts, wide * 2.0, 1.0 - drifts) * 0.7;  // bends the far mottling's rows out of line
	float sc = mix(tex_scale, tex_scale * 0.02, far_shell);
	vec3 p = wpos * sc;
	float junk = st.r;
	float state = floor(st.g * 255.0 / 36.0 + 0.5);
	float n = dot(tri(tex_rubble, wpos * mix(0.031, 0.002, far_shell), w), vec3(0.33));
	float dirty = smoothstep(0.38, 0.62, junk + (n - 0.45) * 0.7);
	float contact = 0.0;
	if (trail_size > 0.0) {
		// [fx] Near Lumi the dirt lies where junk still lies: swept ground is clean at once, and a
		// finished hex gives up its last dirt in a wipe outward from him.
		vec2 tuv = vec2(dot(wpos, trail_ax), dot(wpos, trail_az)) / trail_size + 0.5;
		vec2 te = min(tuv, 1.0 - tuv);
		float cover = smoothstep(0.0, 0.1, min(te.x, te.y)) * step(0.0, dot(wpos, trail_dir));
		vec2 trail = texture(trail_tex, tuv).rg;
		float swept = smoothstep(0.35, 0.6, trail.r + (n - 0.45) * 0.4);
		// Where a cleared hex meets one full of trash the dirt runs out in ragged tongues. (Cut at a fixed
		// value it followed the ground's triangles: a pale hexagon with ruler-straight sides.)
		float fray = (vnoise3(wpos * 0.42 + 13.0) - 0.5) * 0.62 + (vnoise3(wpos * 1.7 + 2.0) - 0.5) * 0.3 + (n - 0.45) * 0.5;
		float lying = smoothstep(0.4, 0.6, trashy + fray * 4.0 * trashy * (1.0 - trashy)) * step(0.004, junk / max(trashy, 0.05)) * (1.0 - swept);
		// Surviving pieces still touch the swept ground.
		contact = trail.g * cover * step(0.004, junk) * step(state, 0.5);
		dirty = mix(dirty, lying, cover);
		float hold = rev * smoothstep(reveal_r - reveal_edge, reveal_r, distance(wpos, reveal_from)) * (1.0 - swept);
		dirty = max(dirty, hold * cover);
	}
	vec3 dirt = mix(tri(tex_dirt, p, w), tri(tex_rubble, tpos * sc * 1.3, tw), 0.55) * vec3(0.43, 0.4, 0.37);  // [a2] dark damp grime, as the owner's world target (was 0.6, 0.53, 0.46: pale tan under the noon sun)  // [v1world] grimier (was 0.78, 0.7, 0.62): trashed ground reads dark, as on the flat field
	float grain = dot(dirt, vec3(0.333));  // [water] pebble detail for the beach (before the far trash mottling)
	// [v1world] Past the litter carpet's reach the junk ground still reads as trash: bags, rust and
	// paper mottled from the rubble texture (mipmapped, so stable far off), fading in with distance.
	float far_k = far_shell > 0.5 ? 1.0 : smoothstep(45.0, 95.0, length(VERTEX));
	float tl = dot(tri(tex_rubble, wpos * 0.09 + bend, w), vec3(0.333));
	float tl2 = dot(tri(tex_rubble, tpos * 0.19 + 3.7 + bend, tw), vec3(0.333));
	vec3 trash = mix(far_dark, far_mid, smoothstep(0.28, 0.5, tl + (drifts - 0.5) * 0.3));
	trash = mix(trash, far_pale, smoothstep(0.55, 0.68, tl2 + (tl - 0.42) * 0.35 + (drifts - 0.5) * 0.4 + (land - 0.5) * 0.1) * 0.7 * smoothstep(0.2, 0.7, drifts));  // [first-hour] was paler and wider: the far land read as bare sand from the air
	// [first-hour] Owner's reference: dark, grimy, wet street ground, not bright orange dry dirt. The
	// trashed ground sits darker and greyer (its warmth stays in the low sun and the rust).
	dirt = mix(dirt, vec3(dot(dirt, vec3(0.3, 0.5, 0.2))) * vec3(0.92, 0.95, 1.0), 0.38) * 0.8;
	dirt = mix(dirt, trash, far_k * 0.7) * tint_dirt;
	// [a2] The ground ramp (art direction, review 2 X1), one place for every track: dirty = dusty matt
	// grime, lighter; SWEPT = dark damp earth (this `clean`), darker than the dirt it was under, so
	// the reward reads at a glance; then moss in the cracks, then grass (verd, below).
	dirt = mix(dirt, vec3(0.2, 0.18, 0.155) * tint_dirt, 0.3 * (1.0 - far_k));
	dirt *= mix(vec3(0.72, 0.75, 0.8), vec3(1.26, 1.18, 1.06), land);
	float grit_k = 0.0;
	float ash_k = 0.0;
	if (ground_drift.a + ground_stain.a > 0.0) {
		// [anvil-look] World-space, so the patches cross cell borders and stay put. The drift noise
		// is squeezed along the planet's axis: streaks run east-west, as a steady wind lays them.
		float sz = vnoise3(wpos * 0.011 + 3.0) * 0.65 + vnoise3(wpos * 0.043 + 9.0) * 0.35;
		float fray = vnoise3(wpos * 0.21 + 5.0);  // ragged edges and thin places, so no patch is a flat blot
		float stain_k = max(smoothstep(0.5, 0.8, sz + (n - 0.45) * 0.2 + (fray - 0.5) * 0.16) * mix(0.55, 1.0, fray), in_town * 0.85) * ground_stain.a;
		dirt = mix(dirt, ground_stain.rgb * (0.55 + n), stain_k);
		vec3 sp = vec3(wpos.x * 0.3, wpos.y, wpos.z * 0.3);
		float dz = vnoise3(sp * 0.035) * 0.6 + vnoise3(sp * 0.11 + 7.0) * 0.4;
		float drift_k = smoothstep(0.48, 0.74, dz + (n - 0.45) * 0.2 + (fray - 0.5) * 0.14) * mix(0.5, 1.0, fray) * ground_drift.a;
		dirt = mix(dirt, ground_drift.rgb * (0.66 + 0.75 * n), drift_k);
		grit_k = stain_k;
		ash_k = drift_k;
	}
	vec3 clean = mix(tri(tex_clean, p, w), tri(tex_dirt, tpos * sc * 0.7, tw), 0.45) * vec3(0.33, 0.305, 0.285) * tint_clean * mix(0.88, 1.12, land);
	// Swept, the same beds still show, faintly: dark grit where the stain lay, a pale dust where the ash drifted.
	// Without them a swept yard was one flat colour from wall to wall.
	clean = mix(clean, clean * vec3(0.4, 0.5, 0.58), grit_k * 0.8);
	clean = mix(clean, mix(clean, ground_drift.rgb * (0.4 + 0.6 * n), 0.6), ash_k * 0.7);
	vec3 grass = tri(tex_grass, p * 0.8, w) * vec3(0.85, 1.0, 0.8) * tint_grass;
	// The old planted / growing / restored lawn (state 2-4) only where CellVerdure draws no green: on a
	// self-greening hex it laid a hard-edged lawn over the whole cell the moment its first plant came up.
	float green = smoothstep(1.5, 2.5, state + (n - 0.45)) * (1.0 - smoothstep(0.0, 0.012, verd));
	// [v6life] Clean ground greens over time (plants/cell_verdure.gd): grass creeps in from patches
	// (a soft low-frequency mask, finer breakup near), thin and yellow-green at its edge, with moss
	// darkening the soil just ahead of it. The tufts and flowers are CellVerdure's.
	float gcov = 0.0;
	float fine = 0.0;
	vec3 gcol = grass;
	if (verd > 0.004) {
		float dist = length(VERTEX);
		float near_k = 1.0 - smoothstep(110.0, 200.0, dist);
		float m = verd_mask(wpos);
		float k = verd * 1.5 - 0.05 - m;
		gcov = mix(smoothstep(0.2, 0.75, verd * 1.5 - 0.05), smoothstep(-0.03, 0.09, k), near_k);
		// [light] Drifts (CellVerdure.drift / drift_bar, the same noise): near Lumi the sward is thin
		// between the clumps and the soil shows, less so as the land gets richer.
		float drift = vnoise3(wpos * 0.4) * 0.6 + vnoise3(wpos * 1.3) * 0.4;
		float dbar = mix(0.58, 0.34, smoothstep(0.34, 1.0, verd));
		gcov *= mix(1.0, 0.25 + 0.75 * smoothstep(dbar - 0.14, dbar + 0.05, drift), near_k * (1.0 - 0.5 * smoothstep(0.86, 1.0, verd)));
		// Our own greens over the grass texture's light and dark (the texture itself is a dry yellow).
		float gl = dot(grass, vec3(0.3, 0.5, 0.2));
		float lush = smoothstep(0.02, 0.3, k) * smoothstep(0.3, 0.9, verd);
		// [light] The closed sward is a mid green (0.11, 0.27, 0.07 read as a dark olive floor under lime tufts).
		gcol = mix(vec3(0.2, 0.25, 0.095), vec3(0.15, 0.235, 0.08), lush) * (0.35 + 1.6 * gl) * (0.8 + 0.5 * n) * tint_grass;
		// [v7look] Break the lawn up (it rendered as one flat lime carpet, which the owner has rejected
		// before): darker clumps and sunlit dry tips at two scales, a little warmer where it is thin.
		float clump = vnoise3(wpos * 1.9) * 0.6 + vnoise3(wpos * 5.3) * 0.4;
		fine = vnoise3(wpos * 13.0);
		gcol *= mix(0.7, 1.15, clump) * mix(0.85, 1.08, fine);  // [light] the sward in shade fell under the dusk ground number
		gcol = mix(gcol, gcol * vec3(1.12, 1.05, 0.8), smoothstep(0.55, 0.85, clump) * (1.0 - lush * 0.3));  // [light] dry tips, quieter: on the dark swept earth the old ones read yellow-lime
		clean = mix(clean, clean * vec3(0.78, 0.86, 0.7), smoothstep(-0.25, 0.0, k) * (1.0 - gcov) * 0.7);
		// [art7] The first comers, ahead of the grass edge: moss along wandering cracks and in the damp
		// hollows (where the mask is low, the same spots the grass reaches first). Near only.
		// [light] The cracks are thin and broken (they drew as a net of dark worms across clean ground).
		float crack = (1.0 - smoothstep(0.004, 0.022, abs(vnoise3(wpos * 0.8 + 7.3) - 0.5))) * smoothstep(0.35, 0.7, vnoise3(wpos * 0.31 + 2.0));
		float damp = (1.0 - smoothstep(0.25, 0.5, m)) * smoothstep(0.45, 0.75, clump);
		float pion = smoothstep(-0.6, -0.12, k) * smoothstep(0.0, 0.06, verd) * (1.0 - gcov) * near_k;
		clean = mix(clean, moss_col * (0.6 + 0.9 * fine) * tint_grass, max(crack, damp * 0.75) * pion * 0.85);  // [light] moss green (it read as oil stains)
		// [art7] Under the grass clumps the sward is deep and shaded, not lime: the plants of the flora
		// kit carry the light greens. Far off, where no plants are drawn, the land that would carry
		// bushes and trees darkens in crown-sized blots, so a restored district reads wooded from afar.
		gcol *= mix(1.0, 0.9, near_k * smoothstep(0.1, 0.5, k));
		float wood = smoothstep(0.5, 1.0, k) * smoothstep(60.0, 110.0, dist);
		float crown = smoothstep(0.48, 0.66, vnoise3(wpos * 0.19 + 3.1) * 0.7 + vnoise3(wpos * 0.53) * 0.3);
		gcol = mix(gcol, gcol * vec3(0.5, 0.62, 0.48), wood * crown * 0.8);
		if (ground_scrub.a > 0.0) {
			// [anvil-look] A second plant in thickets among the first green (red-leaf scrub on Anvil).
			float thick = smoothstep(0.5, 0.64, vnoise3(wpos * 0.09 + 5.0) * 0.65 + vnoise3(wpos * 0.37 + 1.0) * 0.35);
			gcol = mix(gcol, ground_scrub.rgb * (0.35 + 1.6 * gl) * mix(0.7, 1.15, clump), thick * ground_scrub.a);
		}
	}
	green = max(green, gcov);
	vec3 col = mix(mix(clean, gcol, green), dirt, dirty);
	// Biome tints (frost, dust, marsh) so regions read from orbit.
	col = mix(col, vec3(0.86, 0.9, 0.95), frost_cover * region.x);
	col *= mix(vec3(1.0), vec3(1.12, 0.98, 0.8), region.y) * mix(vec3(1.0), vec3(0.85, 0.95, 0.8), region.z);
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
	float open_k = far_shell > 0.5 ? 1.0 : smoothstep(50.0, 75.0, length(VERTEX));
	// [water] Its edge sits on the waterline (it faded over most of the bank).
	float ow = (far_shell > 0.5 ? water : smoothstep(WL - 0.06, WL + 0.03, wet)) * open_k;
	// [water] The far water as the lake surface (sphere_water.gdshader): the same body colours, long
	// waves, fresnel sky and glints, so there is no seam where the near lakes end. Far off, each wave
	// fades out once it is a few pixels long (it shimmered as moire) and the slope it took widens
	// the sun's glitter and lowers the grazing mirror instead (the far lake read as a pale slab).
	// Slow, large wind patches ruffle clean water (alive from a distance); dirty water lies flat
	// and oily with drifting scum rafts (stagnant). A light band and soft foam line its coasts.
	vec3 wem = vec3(0.0);
	float fp = max(length(dFdx(wpos)), length(dFdy(wpos)));  // metres per pixel (outside the branch: derivatives)
	if (ow > 0.001) {
		float c = clamp(1.0 - junk, 0.0, 1.0);  // as SphereWater._tint
		float calm = 1.0 - c;
		float far_m = far_shell > 0.5 ? 1.0 : smoothstep(70.0, 170.0, length(VERTEX));
		// Water seen a few hundred metres off is mostly the ocean's (small lakes shrink to slivers):
		// it takes the sea's bluer body and full long waves (the near lake knows which it is; we cannot).
		float sea = smoothstep(140.0, 380.0, length(VERTEX)) * 0.8;
		float drift = TIME * 0.012;
		float wpat = vnoise3(wpos * 0.017 + vec3(drift, drift * 0.4, -drift * 0.7)) * 0.65 + vnoise3(wpos * 0.055 + vec3(-drift * 1.6, 0.0, drift * 1.3)) * 0.35;
		float rough = mix(1.0, mix(0.4, 1.5, smoothstep(0.32, 0.68, wpat)), far_m * c);
		const float slow = 0.8;  // as river_surface.gdshaderinc: one pace for clean and dirty water
		vec3 g = vec3(0.0);
		float lost = 0.0;
		// Keep the lookup tables local. GLES retains global array names on each shader compile.
		const vec3 WD[4] = vec3[](vec3(0.71, 0.12, 0.69), vec3(-0.35, 0.62, 0.70), vec3(0.88, -0.45, 0.15), vec3(-0.6, -0.5, 0.62));
		const float WK[4] = float[](0.698132, 1.102313, 1.847996, 2.991993);
		const float WSP[4] = float[](3.746661, 2.981677, 2.302834, 1.809809);
		const float WS[4] = float[](0.05, 0.05, 0.045, 0.04);
		for (int i = 0; i < 4; i++) {
			float wph = dot(wpos, WD[i]) * WK[i] - TIME * WSP[i] * slow * WK[i] + float(i) * 1.7;
			float a = WS[i] * mix(1.0, i < 3 ? 0.86 : 0.55, calm) * (i < 2 ? mix(0.65, 1.0, sea) : 1.0) * rough;
			float keep = 1.0 - smoothstep(0.5, 1.3, fp * WK[i]);
			g += WD[i] * a * keep * cos(wph);
			lost += a * a * (1.0 - keep * keep);
		}
		g -= up * dot(g, up);
		vec3 nw = normalize(up - g);
		float sl = sqrt(lost * 0.5);  // rms slope filtered away
		float scum_w = smoothstep(0.62, 0.8, wpat) * calm * mix(0.35, 1.0, far_m);  // [light] about 15% of dirty water at most
		// Depth: the ground only knows the first cell off a coast (wet saturates there), while the near
		// lake deepens over ~22 m, so open water stops a little short of the lake's deepest colour and
		// the shallows take all of that cell: the colour step where the near ring ends stays small.
		float deep = smoothstep(WL, 1.0, wet) * 0.8;
		vec3 wcol = mix(mix(MURKY_SHALLOW, mix(CLEAR_SHALLOW, SEA_SHALLOW, sea), c), mix(MURKY_DEEP, mix(CLEAR_DEEP, SEA_DEEP, sea), c), deep);
		wcol = mix(wcol, SCUM, scum_w * 0.35);
		float foam = (1.0 - smoothstep(WL, WL + 0.13, wet)) * smoothstep(WL - 0.05, WL, wet) * (0.5 + 0.5 * far_m);
		vec3 foam_c = mix(vec3(0.5, 0.5, 0.44), vec3(0.78, 0.85, 0.84), c);
		float ndv = clamp(dot(nw, vw) + sl * 1.5, 0.0, 1.0);
		float fres = 0.05 + 0.95 * pow(1.0 - ndv, 4.0);  // [first-hour] as sphere_water.gdshader
		vec3 rv = reflect(-vw, nw);
		float el = clamp(dot(rv, up) + sl * 2.0, 0.0, 1.0);
		vec3 sky = mix(sky_hor, sky_zen, mix(0.3, 0.05, sky_low) + mix(0.7, 0.95, sky_low) * smoothstep(0.0, mix(0.45, 0.85, sky_low), el));  // [first-hour] low sun: the warm band reaches higher in the mirror
		fres = min(1.0, fres + 0.16 * sky_low);
		// Where the lake surface ends it mirrors as that surface does (river_surface.gdshaderinc), and
		// takes its own calmer mirror farther out: the last near cells stood out as pale hexagons.
		float meet = 1.0 - far_m;
		fres = mix(fres, min(1.0, 0.16 + 0.14 * sky_low + 0.83 * pow(1.0 - ndv, 2.8)), meet);
		sky = mix(sky, vec3(dot(sky, vec3(0.3, 0.5, 0.2))) * vec3(0.9, 0.96, 1.0), 0.35 * (1.0 - c) * (1.0 - sky_low));  // dirty water: a greyed sky, as the near surface
		vec3 rvh = rv - up * dot(rv, up);  // [first-hour] the low sun's glow in the water (as sphere_water.gdshader)
		vec3 sdh = sun_dir - up * dot(sun_dir, up);
		float toward = pow(max(dot(normalize(rvh + vec3(1e-5)), normalize(sdh + vec3(1e-5))), 0.0), 3.0) * sky_low * sun_vis;
		// Wind catches the film in narrow facets. Carry the same sky tint
		// and moving highlights across the near and distant water.
		float facet = smoothstep(-0.06, 0.075, dot(g, vw));
		sky = mix(sky, vec3(dot(sky, vec3(0.27, 0.53, 0.2))) * vec3(0.76, 1.02, 1.13), 0.68 * (1.0 - c));
		sky = mix(sky, sun_col * vec3(1.0, 0.88, 0.72), toward * 0.62);
		sky *= mix(0.64, 1.46, facet);
		float matte = (1.0 - foam * 0.8) * (1.0 - scum_w * 0.6);
		wem = sky * min(fres, mix(0.9, mix(0.8, 0.88, sky_low), sky_day)) * mix(mix(0.5, mix(0.72, 0.82, sea), c), mix(0.78, 0.82, c), meet) * matte * mix(1.5, 1.0, sky_day);
		vec3 hv = normalize(sun_dir + vw);
		float nh = clamp(dot(nw, hv), 0.0, 1.0);
		float es = mix(140.0, 600.0, c);
		float ee = 1.0 / (1.0 / es + lost * 0.5);  // a wider, dimmer glitter path where waves were filtered
		float glint = pow(nh, ee) * mix(0.65, 4.0, c * c) * (ee / es) + pow(nh, 60.0) * mix(0.08, 0.12, c);
		wem += sun_col * glint * sun_vis * matte;
		wem += sun_col * pow(nh, 26.0) * 0.55 * sky_low * sun_vis * matte * mix(0.75, 1.0, c);  // [first-hour] the low sun's path
		wem += mix(sky_hor, sky_zen, 0.5) * 0.3 * (1.0 - sky_day) * (1.0 - foam);  // [art1]
		if (moon_vis > 0.001) {
			float nm = clamp(dot(nw, normalize(moon_dir + vw)), 0.0, 1.0);
			wem += vec3(0.62, 0.72, 1.0) * (pow(nm, mix(90.0, 260.0, c)) * mix(0.35, 1.3, c) + pow(nm, 24.0) * 0.05) * moon_vis * matte;
		}
		if (ice > 0.0) {  // [planet-world] a frozen lake: still, pale, snow blown over it, dark where it is deep
			float drifted = smoothstep(0.42, 0.7, vnoise3(wpos * 0.045) * 0.7 + vnoise3(wpos * 0.21) * 0.3);
			vec3 sheet = mix(vec3(0.42, 0.62, 0.78), vec3(0.16, 0.36, 0.56), deep * mix(0.5, 1.0, c));
			wcol = mix(wcol, mix(sheet, vec3(0.8, 0.87, 0.94), drifted * 0.8), ice);
			foam *= 1.0 - ice;
			wem *= 1.0 - 0.75 * ice;
		}
		col = mix(col, mix(wcol, foam_c, foam * mix(0.3, 0.45, c)), ow);
	}
	// Worn bitumen shows through the dirt in town. Scattered aggregate
	// continues under the weeds and mixed gravel on the river's shoulders.
	float pore = 0.0;
	float paving = 0.0;
	float surface = 0.0;
	if (town_paving && far_shell < 0.5) {
		vec3 asphalt = tri(tex_paving, wpos * 0.155, w);
		float exposure = OUTPUT_IS_SRGB ? 4.4 : 22.5;
		float stone = dot(asphalt, vec3(0.26, 0.53, 0.21)) * exposure;
		float broken = smoothstep(0.25, 0.77, tl2 + (tl - 0.4) * 0.6);
		float undergrowth = smoothstep(0.45, 0.99, green);
		surface = (1.0 - smoothstep(0.29, 0.50, wet)) * (1.0 - far_k) * (1.0 - undergrowth);
		float extent = smoothstep(0.12, 0.85, in_town + (broken - 0.5) * 0.28);
		float deposits = clamp(0.55 * broken + 0.45 * smoothstep(0.075, 0.26, grain), 0.0, 1.0);
		float salt = clamp(1.0 + (stone - 1.0) * (OUTPUT_IS_SRGB ? 1.56 : 0.82), 0.43, 2.05);
		pore = clamp((salt - 1.0) * 0.92 + (deposits - 0.5) * 0.48, -0.75, 0.68) * surface;
		float river = smoothstep(0.01, 0.16, wet);
		paving = surface * max(extent, dirty * (0.22 + 0.45 * river));
		vec3 tar = mix(vec3(0.095, 0.107, 0.125), vec3(0.192, 0.162, 0.130), dirty * (0.16 + deposits * 0.84));
		if (!OUTPUT_IS_SRGB) { tar *= 0.58; }
		col = mix(col, tar * (0.78 + 0.46 * deposits), paving * 0.94);
		col *= 1.0 + pore * 0.77;
		pn += (tl - tl2) * 0.43 - pore * 0.17;
	}
	// Old municipal asphalt. Reuse the sampled rubble, damp patches and fine
	// grass to keep the wear fixed to the ground, including across chunk seams.
	if (service_lane.w > 0.0 && far_shell < 0.5 && wet < 0.34) {
		float across = abs(dot(up, service_lane.xyz)) * service_lane.w;
		float inside = dot(up, service_span.xyz) - service_span.w;
		if (across < 3.6 && inside > 0.0) {
			// Feather the ends over four metres and give way to the natural bank.
			float end_band = 4.0 * sqrt(max(0.0, 1.0 - service_span.w * service_span.w)) / service_lane.w;
			float span = smoothstep(0.0, max(0.0000001, end_band), inside) * (1.0 - smoothstep(0.05, 0.34, wet));
			span *= 1.0 - smoothstep(90.0, 160.0, length(VERTEX));
			float chips = tl2 - tl;
			float edge = across + (pn - 0.5) * 0.64 + chips * 0.55;
			float verge = smoothstep(1.15, 2.14, edge);
			float regrowth = smoothstep(0.08, 0.75, verd) * (1.0 - dirty);
			float road = span * (1.0 - smoothstep(1.96, 2.52, edge)) * (1.0 - 0.9 * verge * regrowth);

			// Paired wheel ruts, interrupted tar repairs and the last islands of
			// amber paint. Thin details die away before they shimmer at distance.
			float detail = 1.0 - smoothstep(0.035, 0.16, fp);
			float rut = 1.0 - smoothstep(0.10, 0.42, abs(across - 0.86 + (pn - 0.5) * 0.09));
			float tar = (1.0 - smoothstep(0.002, 0.011, abs(pn + 0.045 * chips - 0.435))) * smoothstep(0.23, 0.5, tl) * detail;
			float along = dot(up, cross(service_lane.xyz, service_span.xyz)) * service_lane.w;
			float dash = abs(fract(along / 5.2) - 0.5) * 5.2;
			float paint = (1.0 - smoothstep(0.055, 0.088, across)) * (1.0 - smoothstep(0.77, 0.93, dash + chips * 0.3));
			paint *= smoothstep(0.28, 0.64, pn + chips * 1.4) * (1.0 - tar) * detail;
			vec3 asphalt = vec3(0.077, 0.074, 0.071) * (0.77 + 1.55 * grain + 0.48 * chips);
			asphalt *= 1.0 - 0.13 * rut - 0.42 * tar;
			asphalt = mix(asphalt, vec3(0.68, 0.33, 0.065), paint * 0.68);
			asphalt = mix(asphalt, dirt, dirty * (0.18 + verge * 0.34));
			col = mix(col, asphalt, road);

			// Grass advances from both shoulders, then ivory and gold drifts
			// open in the same fine clumps as the surrounding sward.
			float bank = span * verge * regrowth * (1.0 - smoothstep(2.3, 3.4, edge));
			float bloom = smoothstep(0.69, 0.84, fine) * smoothstep(0.45, 0.62, pn) * (1.0 - smoothstep(0.018, 0.06, fp));
			vec3 petals = mix(vec3(0.91, 0.59, 0.13), vec3(0.91, 0.87, 0.66), smoothstep(0.31, 0.49, n));
			col = mix(col, mix(gcol, petals, bloom), bank * 0.85);
			// Let the existing wet surface shade the worn tracks and gutters.
			pn += road * (0.045 * rut + 0.065 * verge);
			green = max(green * (1.0 - road), bank);
			dirty *= 1.0 - road * 0.62;
		}
	}
	// Carry the two ramps onto dry land. Test the distance to the span
	// first so the rest of Verdance skips the paving and paint work.
	if (wend_center.w > 0.0 && far_shell < 0.5 && wet < 0.39) {
		vec3 rel = wpos - wend_center.xyz;
		float reach = wend_center.w + wend_axis.w + 2.0;
		if (dot(rel, rel) < reach * reach) {
			vec2 q = vec2(dot(rel, wend_axis.xyz), dot(rel, wend_side.xyz));
			float run = abs(q.x) - wend_center.w;
			if (run > -2.0 && abs(q.y) < wend_bay.y + wend_bay.w + 1.0) {
				float aa = clamp(fp * 0.55, 0.012, 0.17);
				float detail = 1.0 - smoothstep(0.05, 0.18, fp);
				float chip = clamp(0.44 * (pn - 0.5) + 0.32 * (tl2 - tl), -0.24, 0.24);
				float fade = smoothstep(-2.0, -0.5, run) * (1.0 - smoothstep(0.07, 0.39, wet));
				fade *= 1.0 - smoothstep(68.0, 106.0, length(VERTEX));
				float worn = smoothstep(0.0, wend_axis.w, run);
				float edge = abs(q.y) - wend_side.w + chip * worn;
				float drive = 1.0 - smoothstep(-aa, aa + 0.12, edge);
				drive *= 1.0 - smoothstep(0.56 * wend_axis.w, wend_axis.w, run + chip * 3.0);
				// The pullout is on the controls' side of the west ramp only.
				vec2 pad = q + vec2(wend_center.w, 0.0) - wend_bay.xy;
				vec2 b = abs(pad) - wend_bay.zw;
				float bay = 1.0 - smoothstep(-aa, aa + 0.10, max(b.x, b.y) + chip * 0.25);
				float cover = fade * max(drive, bay);
				float kerb = smoothstep(-0.74 - aa, -0.66 + aa, edge);
				float track = 1.0 - smoothstep(0.08, 0.46, abs(abs(q.y) - 0.95 + chip * 0.38));
				vec3 tar = OUTPUT_IS_SRGB ? vec3(0.165, 0.172, 0.185) : vec3(0.024, 0.026, 0.029);
				vec3 concrete = OUTPUT_IS_SRGB ? vec3(0.36, 0.344, 0.316) : vec3(0.108, 0.098, 0.083);
				vec2 seam = abs(mod(pad + 0.67, 1.34) - 0.67);
				float cut = mix(abs(mod(run + 0.6, 1.2) - 0.6), min(seam.x, seam.y), bay);
				concrete *= 1.0 - 0.34 * detail * (1.0 - smoothstep(0.006, 0.024 + aa, cut));
				vec3 bed = mix(tar * (1.0 - 0.16 * track), concrete, max(kerb, bay));
				bed *= 0.98 + 0.24 * chip + 0.6 * (grain - 0.14);
				bed = mix(bed, dirt, dirty * (0.28 + 0.36 * worn));
				// Match the 17 cm ochre stripe applied to the repaired kerbs.
				float stripe = 1.0 - smoothstep(0.085 - aa, 0.085 + aa, abs(edge + 0.47));
				stripe *= (1.0 - bay) * detail * (1.0 - worn) * (wend_fixed ? 1.0 : 0.0);
				bed = mix(bed, OUTPUT_IS_SRGB ? vec3(0.83, 0.59, 0.22) : vec3(0.66, 0.31, 0.04), stripe * (1.0 - 0.48 * dirty));
				col = mix(col, bed, cover);
				green *= 1.0 - cover;
				pn += cover * (0.045 * track - 0.095 * max(kerb, bay));
				surface = max(surface, cover);
			}
		}
	}
	// [art3] Damp patches and standing puddles on level ground (world-space noise, so they stay put
	// and cross cell borders): damp ground is darker and a little glossy, a puddle is a dark mirror.
	// Grass drinks them; the far shell only gets the darkening.
	float level = smoothstep(0.965, 0.992, dot(wnrm, normalize(wpos)));  // [first-hour] was 0.985..0.998: hardly any ground counted as level
	float soak = wetness * (1.0 - green * 0.8) * (1.0 - water);
	float damp = smoothstep(0.3, 0.56, pn) * soak;
	// A shallow pool among the rubbish reflects through the same silt as the
	// streets. Only a swept patch gets the full mirror back. Leave shore water alone.
	float silt = dirty * (1.0 - smoothstep(0.12, 0.4, wet)) * (1.0 - far_shell);
	float puddle = smoothstep(0.575, 0.64, pn) * soak * level * (1.0 - far_shell);
	puddle *= (1.0 - 0.74 * silt) * (1.0 - contact);
	// While the cell still has junk, silt clouds its pools (as town_road.gdshader): a swept spot
	// beside the dirt would otherwise shine like spilled paint. A clean cell mirrors in full.
	float murk = smoothstep(0.04, 0.4, junk) * (1.0 - smoothstep(0.12, 0.4, wet)) * (1.0 - far_shell);
	// [first-hour] A puddle mirrors our own sky (as the water does: the renderer's probe showed a grey
	// smear on opengl3), warm toward a low sun; damp ground takes a faint sheen of it.
	if (damp > 0.01 && far_shell < 0.5) {
		float pf = 0.16 + 0.84 * pow(1.0 - clamp(dot(up, vw), 0.0, 1.0), 3.0);  // more than physics from the high play camera: a puddle must read as a mirror
		vec3 prv = reflect(-vw, up);
		vec3 psky = mix(sky_hor, sky_zen, (0.15 + 0.85 * smoothstep(0.0, 0.5, clamp(dot(prv, up), 0.0, 1.0))) * mix(1.0, 0.45, sky_low));  // low sun: more of the warm band, less of the blue dome
		// Thin water over dark ground shows the sky nearly grey. The bare zenith
		// blue on a swept cell read as spilled paint, so only a trace of it stays.
		psky = mix(psky, vec3(dot(psky, vec3(0.3, 0.5, 0.2))) * vec3(0.98, 1.0, 1.03), 0.82);
		vec3 prh = prv - up * dot(prv, up);
		vec3 psd = sun_dir - up * dot(sun_dir, up);
		float ptw = pow(max(dot(normalize(prh + vec3(1e-5)), normalize(psd + vec3(1e-5))), 0.0), 3.0) * sky_low * sun_vis;
		psky = mix(psky, sun_col * vec3(1.0, 0.84, 0.66), ptw * 0.55);
		sheen += psky * pf * (1.0 - 0.32 * surface) * (puddle * 0.85 * (1.0 - 0.78 * murk) + damp * (1.0 - puddle) * 0.1) * mix(1.4, 1.0, sky_day);
	}
	col *= mix(1.0, 0.66, wetness * (1.0 - green * 0.6) * (1.0 - water) * 0.6);  // the whole ground sits darker
	col *= mix(1.0, 0.7, damp);
	col = mix(col, col * 0.4 + vec3(0.006), puddle);
	col *= (1.0 - 0.59 * contact) * (1.0 - 0.17 * silt);
#ifdef CB_PATTERN
	if (cb_pattern > 0.0) {
		// Dirty land carries a faint hatch, wider far off and there half as strong, or it looked like
		// ploughed fields from the air; its mean shade is the ground's own.
		float off = far_shell > 0.5 ? 1.0 : smoothstep(40.0, 110.0, length(VERTEX));
		float lines = far_shell > 0.5 ? cb_hatch(wpos, up, 28.0)
			: mix(cb_hatch(wpos, up, 1.6), cb_hatch(wpos, up, 14.0), off);
		col *= 1.0 + cb_pattern * dirty * (1.0 - water) * (1.0 - ow) * mix(0.3, 0.15, off) * (1.0 - 2.0 * lines);
	}
#endif
	col = mix(col, col * lod_color, lod_tint);
	// Stones and grit near the camera catch the sun on one side: the texture's own light and dark taken as
	// height, shaded here in the colour. (Turning NORMAL instead cost a third of the frame.) It fades
	// before a stone is a few pixels wide, and with the sun.
	float bump = (1.0 - smoothstep(0.012, 0.045, fp)) * (1.0 - far_shell) * (1.0 - water) * (1.0 - puddle) * (1.0 - green * 0.8) * (1.0 - surface) * sun_vis;
	float lie = mix(dot(clean, vec3(0.6)), grain, dirty) * 0.1;
	vec3 px = dFdx(wpos);
	vec3 py = dFdy(wpos);
	vec3 rx = cross(py, wnrm);
	vec3 ry = cross(wnrm, px);
	float area = dot(px, rx);
	vec3 lean = (dFdx(lie) * rx + dFdy(lie) * ry) * sign(area) / max(abs(area), 1e-7);
	col *= 1.0 - bump * clamp(dot(lean, sun_dir), -0.35, 0.35);
	ALBEDO = col;
	ROUGHNESS = mix(mix(mix(mix(0.78, 0.96, dirty), 0.6, water), 1.0, ow), 0.3, damp * (1.0 - ow) * (1.0 - dirty * 0.8));  // [a2] swept earth: its wet patches mirror the sky (art direction's ruling of 9 Dec: 0.25-0.35 in the wet mask); grime is matt
	ROUGHNESS = mix(ROUGHNESS, 0.14 + max(0.2 * silt, 0.4 * murk) + 0.19 * surface, puddle);
	ROUGHNESS = mix(ROUGHNESS, 0.5, film * (1.0 - ow) * 0.6);  // [water] the swash film
	SPECULAR = mix(mix(mix(0.35, 0.4, water), 0.0, ow), 0.6, puddle);  // [v4world] open water: the sky is our own (wem)
	// Low sun catches the puddles between the weeds. The plants themselves
	// scatter it, even where a wet road and a restored verge share a cell.
	float dry_cover = (1.0 - water) * (1.0 - far_shell) * (1.0 - puddle) * (1.0 - film);
	float diffuse = dry_cover * smoothstep(0.14, 0.82, green) * (1.0 - dirty);
	ROUGHNESS = mix(ROUGHNESS, max(ROUGHNESS, 0.94), diffuse);
	SPECULAR *= (1.0 - 0.91 * diffuse) * (1.0 - 0.31 * surface) * (1.0 - 0.56 * silt) * (1.0 - 0.7 * contact);
	EMISSION = wem * ow + sheen * (1.0 - ow) * (1.0 - 0.56 * silt) * (1.0 - 0.74 * contact);
}
