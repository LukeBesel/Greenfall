shader_type spatial;
// [a2] Town streets and pavements (planet/sites/town_road.gd), after the owner's world target
// (docs/reference/world_target.jpg): dark damp asphalt and stone, tar-sealed cracks, patches, gutters
// that hold water, puddles that mirror the sky. One surface language for every street of a town.
// The clean-up shows on it: under junk the surface lies under a dull dusty film with stains and no
// sheen; a cleaned stretch is dark, damp and crisp.
//   UV       site metres (x, z)
//   UV2.x    owner cell (the globe's state texture; -1 = none), UV2.y across the strip -1..1
//   COLOR.a  how solid the strip is here (ends break up into the ground)
render_mode diffuse_burley;
#define WET_ASPHALT  // muted puddles; cars and the pad keep their own mirror
#include "res://art/shaders/street_sky.gdshaderinc"

uniform sampler2D state_tex : filter_nearest;
uniform int state_w = 512;
uniform sampler2D surf_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D surf_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tex_scale = 0.22;
uniform vec3 tint : source_color = vec3(0.3, 0.3, 0.31);
uniform float paving = 0.0;      // 1: pavement slabs (joints, kerb stones) instead of asphalt
uniform float wetness = 0.8;
uniform vec3 film : source_color = vec3(0.36, 0.342, 0.318);  // the dust and grime over an uncleaned stretch: paler than the swept asphalt, never black
uniform vec3 pos_seed = vec3(0.0);  // per town: the same street pattern does not repeat from town to town
uniform vec2 street_grid = vec2(0.0);  // block pitch, half street width. Zero on single strips.
uniform vec4 walk_ring = vec4(0.0, 0.0, 0.0, 1.3);  // block pitch, kerb, wall foot, slab width
uniform sampler2D town_roofs : filter_linear, repeat_disable, hint_default_black;
uniform bool mirror_roofs = false;
uniform bool forecourt = false;
uniform float bridge_half_width = 0.0;
uniform bool wend_fixed = false;
uniform int court_cells[16];  // 4 x 4 owner cells across an 18 m lot
uniform sampler2D life_tex : filter_nearest;
uniform float life_on = 0.0;
uniform vec2 life_origin = vec2(0.0); // forecourt plates use lot-local metres

// [fx] The clean trail (art/clean_trail.gd; CleanTrail.register): 1 where junk was taken near Lumi.
uniform sampler2D trail_tex : filter_linear, repeat_disable, hint_default_black;
uniform vec3 trail_ax = vec3(1.0, 0.0, 0.0);
uniform vec3 trail_az = vec3(0.0, 0.0, 1.0);
uniform vec3 trail_dir = vec3(0.0, 1.0, 0.0);
uniform float trail_size = 0.0;
uniform float reveal_cell = -1.0;
uniform vec3 reveal_from;
uniform float reveal_r = 0.0;
uniform float reveal_edge = 1.6;

varying float v_junk;
varying float v_soiled;
varying float v_repair;
varying float v_green;
varying float v_reveal;
varying vec3 v_wpos;

void vertex() {
	int idx = UV2.x < -0.5 ? -1 : int(UV2.x + 0.5);
	v_repair = 0.0;
	if (bridge_half_width > 0.0) {
		// The bridge has no street cells. Paying for the crossing lays
		// fresh asphalt along the entire span, including both ramps.
		v_repair = wend_fixed ? 1.0 : 0.0;
		UV = VERTEX.xz;
		UV2 = vec2(-1.0, VERTEX.z / bridge_half_width);
		idx = -1;
		TANGENT = vec3(1.0, 0.0, 0.0);
		BINORMAL = vec3(0.0, 0.0, 1.0);
	} else if (forecourt) {
		// Kit plates have local metres and baked AO. Keep the mesh shared and
		// take the owner from this lot, including on the split slab halves.
		UV = VERTEX.xz;
		UV2.y = 0.0;
		ivec2 tile = ivec2(clamp(floor((UV + 9.0) / 4.5), vec2(0.0), vec2(3.0)));
		idx = court_cells[tile.y * 4 + tile.x];
		TANGENT = vec3(1.0, 0.0, 0.0);
		BINORMAL = vec3(0.0, 0.0, 1.0);
	}
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// TownLife.A only rises after the last cleanable cell. The inner
	// vertices either side of a centre line blend two adjoining repairs.
	if (life_on > 0.5 && bridge_half_width == 0.0) {
		vec2 block = floor((UV + life_origin) / 36.0 + 0.5);
		v_repair = textureLod(life_tex, (block + 8.5) / 16.0, 0.0).a;
	}
	v_junk = 0.0;
	v_green = 0.0;
	v_reveal = idx >= 0 && abs(float(idx) - reveal_cell) < 0.5 ? 1.0 : 0.0;
	if (idx >= 0) {
		vec4 st = texelFetch(state_tex, ivec2(idx % state_w, idx / state_w), 0);
		float s_id = floor(st.g * 255.0 / 36.0 + 0.5);
		v_junk = (s_id < 0.5 || s_id > 4.5) ? st.r : 0.0;
		v_green = (s_id > 0.5 && s_id < 4.5) ? st.r : 0.0;
	}
	// Decide occupancy per cell. Applying this step after interpolation
	// covered whole triangles in mud if even one corner had a single can.
	v_soiled = step(0.004, v_junk);
}

float h21(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Site-space reflection through the actual building footprints. The first
// taps are close together to resolve a wall at the pavement edge. Distant
// roofs have a softer edge in a wet road than in the direct view.
float skyline(vec2 site, vec3 ray) {
	vec2 texel = 1.0 / vec2(textureSize(town_roofs, 0));
	vec2 uv = vec2(0.5) + site * texel;
	vec2 step_uv = ray.xz * texel;
	float shade = 0.0;
	float d = 0.0;
	for (int i = 1; i <= 12; i++) {
		d += 0.75 * float(i);
		float h = textureLod(town_roofs, uv + step_uv * d, 0.0).r * 127.5;
		shade = max(shade, smoothstep(0.1, 1.1 + 0.07 * d, h - ray.y * d));
		if (shade >= 0.995) {
			break;
		}
	}
	return shade;
}

void fragment() {
	vec2 p = UV + pos_seed.xz;
	// Metres per pixel along the long axis, including the grazing view down a street.
	float foot = max(length(dFdx(UV)), length(dFdy(UV)));
	float close = 1.0 - smoothstep(0.018, 0.16, foot);
	float across = abs(UV2.y);
	// ends: the strip breaks up, it does not fade
	if (!forecourt && COLOR.a < 0.999) {
		float brk = vnoise(p * 0.9) * 0.6 + vnoise(p * 3.1) * 0.4;
		if (COLOR.a < brk * 0.9 + 0.05) {
			discard;
		}
	}
	vec3 tex = texture(surf_alb, p * tex_scale, 0.48 + 1.25 * v_repair).rgb;
	float tl = dot(tex, vec3(0.333));
	vec3 c = mix(vec3(tl), tex, 0.5) * tint * 2.2;
	float big = vnoise(p * 0.07) * 0.6 + vnoise(p * 0.23 + 4.0) * 0.4;
	c *= mix(0.8, 1.15, big);
	// A fresh top course leaves a trace of aggregate and the slab colours.
	// Worn sealant and old repairs disappear, the expansion joints stay put.
	float age = 1.0 - v_repair;
	float fresh = OUTPUT_IS_SRGB ? mix(0.92, 1.0, paving) : mix(0.66, 0.60, paving);
	c = mix(c, tint * (fresh + 0.055 * (big - 0.5)), 0.60 * v_repair);
	// Broken aggregate at the waterline, measured in metres and filtered
	// before it gets smaller than a pixel. The water itself stays level.
	float chips = vnoise(p * 3.5 + 22.0) - 0.5;
	float grit = (vnoise(p * 9.3) - 0.5) * (1.0 - smoothstep(0.02, 0.08, foot));
	float edge_wear = (chips * 0.74 + grit * 0.46) * close * age;
	float seam = 0.0;
	float rut = 0.0;
	float joint = 0.0;
	vec2 slab_slope = vec2(0.0);
	if (forecourt) {
		// The kit already models the joints and chipped edges.
		c *= (0.74 + 0.26 * COLOR.g) * (0.9 + 0.2 * COLOR.b);
	} else if (paving > 0.5) {
		// Keep mortar lines in site metres like TownGreen. The town seed
		// varies each slab's tone without shifting joints away from roots.
		vec2 g = UV / walk_ring.w;
		vec2 id = floor(g);
		vec2 f = fract(g);
		float hs = h21(id + pos_seed.xz);
		c *= 0.98 + (hs - 0.5) * (0.08 + 0.13 * close) + 0.18 * edge_wear;
		// A narrow mortar joint with a wider chipped lip. Throttle its
		// coverage below a pixel so distant cuts do not widen into bars.
		vec2 d = min(f, 1.0 - f) * walk_ring.w;
		float wear = clamp(0.49 + edge_wear + 0.33 * (big - 0.5), 0.0, 1.0) * age;
		float cut = 0.006 + 0.013 * wear * wear;
		float aa = 0.003 + min(0.055, foot * 0.47);
		joint = (1.0 - smoothstep(cut - aa, cut + aa, min(d.x, d.y))) * min(1.0, cut / aa) * close;
		vec2 bevel = 1.0 - smoothstep(vec2(cut), vec2(cut + 0.017 + 0.023 * wear + aa), d);
		float lip = max(bevel.x, bevel.y) * (1.0 - joint) * close;
		c *= 1.0 - 0.28 * joint + (0.03 + 0.26 * wear) * lip;
		slab_slope = (f * 2.0 - 1.0) * bevel * lip * 0.14;
		// Shallow pools still reflect across the cut.
		seam = joint * (0.26 + 0.32 * age);
	} else {
		// Repair patches with a tar seal. Retire the narrow seam before it shimmers.
		vec2 g = p / 7.0;
		vec2 id = floor(g);
		vec2 f = fract(g);
		float hp = h21(id + 7.7);
		if (hp > 0.62 && age > 0.0) {
			vec2 c0 = vec2(0.25 + 0.5 * h21(id + 1.3), 0.25 + 0.5 * h21(id + 2.9));
			vec2 hw = vec2(0.1 + 0.16 * h21(id + 4.1), 0.08 + 0.14 * h21(id + 5.3));
			vec2 d = abs(f - c0) - hw;
			float edge = 0.002 + min(foot / 7.0, 0.08);
			float border = max(d.x, d.y) + 0.009 * edge_wear;
			// Tar wears away in short stretches along each cut.
			float tar = smoothstep(0.09, 0.55, vnoise(p * 1.8 + 7.5) + edge_wear * 0.4);
			float inside = 1.0 - smoothstep(-edge, edge, border);
			seam = (1.0 - smoothstep(0.0, edge + 0.003, abs(border))) * close * (0.34 + 0.49 * tar) * age;
			c = mix(c, c * mix(0.68, 0.91, h21(id + 9.1)), inside * age);
		}
		// Lose the paired tracks in the intersection and let the gutters turn the corner.
		float straight = 1.0;
		if (street_grid.x > 0.0) {
			vec2 offset = abs(mod(UV, street_grid.x) - street_grid.x * 0.5);
			across = min(offset.x, offset.y) / street_grid.y;
			straight = smoothstep(street_grid.y, street_grid.y + 1.6, max(offset.x, offset.y));
		}
		float wheel = abs(abs(across - 0.46) - 0.18 + (big - 0.5) * 0.055);
		rut = straight * (1.0 - smoothstep(0.02, 0.1 + min(0.1, foot * 0.1), wheel)) * age;
	}
	// tar-sealed cracks wander across both
	if (close > 0.0 && age > 0.0) {
		// Offset a long fault through the aggregate. Contouring the noise
		// directly produced closed rings in the middle of the wheel tracks.
		float bend = vnoise(p * 0.33 + 11.0) * 0.76 + vnoise(p * 1.1 + 3.0) * 0.24;
		float split = fract(dot(p, vec2(0.147, 0.062)) + 0.18 * bend) - 0.5;
		bool slab = paving > 0.5 && !forecourt;
		float cr = 6.2 * abs(split + (slab ? 0.007 * edge_wear : 0.0));
		float crack = (1.0 - smoothstep(0.008, 0.021 + min(0.065, foot) * 0.55, cr)) * smoothstep(0.35, 0.6, vnoise(p * 0.12 + 20.0)) * close;
		seam = max(seam, age * (slab ? crack * (0.47 + 0.43 * edge_wear) : crack));
	}
	c = mix(c, vec3(0.012, 0.012, 0.013), seam * 0.85);
	// gutter: grime and leaf mould gather at the strip's edges
	float gut = smoothstep(0.82, 0.98, across) * (1.0 - paving);
	// water: damp patches, and standing water in the dips and gutters
	float pn = vnoise(p * 0.19 + 31.0) * 0.6 + vnoise(p * 0.71 + 5.0) * 0.4 + gut * 0.16 - seam * 0.03 + rut * 0.07;
	pn += 0.16 * edge_wear + 0.025 * smoothstep(0.60, 0.76, across);
	float dry = 1.0;
	// the film over an uncleaned stretch: dust, dried mud, stains; it drinks the water's sheen
	float fn = vnoise(p * 0.5 + 50.0) * 0.5 + vnoise(p * 2.3) * 0.3 + tl * 0.6;
	// patchy: dried mud lies in sheets with the surface showing between them, thicker in the gutters
	float sheet = smoothstep(0.38, 0.62, vnoise(p * 0.21 + 90.0) * 0.6 + vnoise(p * 0.9 + 13.0) * 0.4 + gut * 0.25);
	float lies = smoothstep(0.08, 0.5, v_junk);
	float contact = 0.0;
	if (trail_size > 0.0) {
		// near Lumi the film lies where junk still lies: a sweep leaves a dark clean path
		vec2 tuv = vec2(dot(v_wpos, trail_ax), dot(v_wpos, trail_az)) / trail_size + 0.5;
		vec2 te = min(tuv, 1.0 - tuv);
		float cover = smoothstep(0.0, 0.1, min(te.x, te.y)) * step(0.0, dot(v_wpos, trail_dir));
		vec2 trail = texture(trail_tex, tuv).rg;
		float swept = smoothstep(0.35, 0.6, trail.r + (fn - 0.7) * 0.3);
		lies = mix(lies, smoothstep(0.03, 0.97, v_soiled) * (1.0 - swept), cover);
		// The last layer of dust lifts at the same front as the soil.
		// Leave the path already exposed by individual pickups untouched.
		if (v_reveal > 0.0) {
			float hold = smoothstep(reveal_r - reveal_edge, reveal_r, distance(v_wpos, reveal_from));
			lies = max(lies, hold * cover * v_reveal * (1.0 - swept));
		}
		// Surviving pieces still touch the swept ground.
		contact = trail.g * cover * step(0.004, v_junk);
	}
	lies *= age;
	float dirty = lies * mix(0.35, 1.0, sheet) * smoothstep(0.3, 0.95, fn + v_junk * 0.3) * (1.0 - 0.45 * rut);
	float stain = smoothstep(0.55, 0.75, vnoise(p * 0.37 + 70.0)) * lies;
	// The damp film is broken up by groups of objects. Its roughness also hides
	// the pinprick sun reflection at the grazing angle of the play camera.
	dry = (1.0 - dirty * 0.85) * (1.0 - 0.6 * lies);
	float damp = smoothstep(0.3, 0.75, pn) * wetness;
	float bank = mix(0.068, 0.028, close);
	float puddle = smoothstep(0.669 - bank, 0.669 + bank, pn) * wetness * dry;
	c *= mix(1.0, 0.78, damp);
	c = mix(c, film * (0.6 + 0.6 * fn), dirty * 0.7);
	c = mix(c, c * vec3(0.62, 0.58, 0.5), gut * (0.18 + 0.62 * age));
	c = mix(c, c * vec3(0.5, 0.42, 0.34), stain * 0.6);
	c = mix(c, c * 0.7, puddle);
	c *= 1.0 - 0.18 * rut - 0.16 * (1.0 - lies);
	c *= 1.0 - lies * (0.11 + 0.13 * sheet + 0.08 * (1.0 - close));
	// Red is green cover only on cleaned land. Reuse the damp depressions
	// and aggregate to root moss in joints under TownGreen's blades. The
	// middle of the walkway and the wheel tracks stay open.
	float moss = 0.0;
	if (v_green > 0.012) {
		float grown = smoothstep(0.05, 0.73, v_green);
		float verge = gut;
		if (walk_ring.x > 0.0 && !forecourt) {
			vec2 local = abs(mod(UV + 0.5 * walk_ring.x, walk_ring.x) - 0.5 * walk_ring.x);
			float edge = max(local.x, local.y);
			float kerb = abs(edge - walk_ring.y);
			float wall = abs(edge - walk_ring.z);
			float corner = 1.0 - smoothstep(walk_ring.y - 4.3, walk_ring.y - 3.2, min(local.x, local.y));
			float spread = smoothstep(0.32, 0.88, v_green) * corner;
			verge = 1.0 - smoothstep(0.085, 0.36 + spread * 0.62, kerb);
			// The inner edge becomes a through path when a courtyard
			// opens. Retire the old wall stain across its new entrance.
			verge = max(verge, age * (1.0 - smoothstep(0.025, 0.32, wall)));
			verge *= 1.0 - 0.78 * v_repair;
			// Moss takes hold in pockets of damp aggregate along the kerb.
			verge *= 0.16 + 0.84 * smoothstep(0.32, 0.71, fn + 0.57 * edge_wear);
		}
		float hold = 0.38 * big + 0.36 * pn + 0.26 * fn;
		float patch = smoothstep(0.48 - 0.19 * grown, 0.71 - 0.18 * grown, hold);
		moss = max(max(seam, joint), verge) * patch * grown * (1.0 - 0.72 * puddle) * (1.0 - lies);
		vec3 bed = mix(vec3(0.046, 0.071, 0.034), vec3(0.15, 0.203, 0.079), clamp(tl + 0.38 * big, 0.0, 1.0));
		c = mix(c, bed, moss * 0.93);
	}
	ALBEDO = c * (1.0 - 0.61 * contact);
	float rough = mix(0.9 - 0.20 * v_repair, 0.39, damp * dry);
	rough = mix(rough, 0.3, seam * 0.5 * dry);
	// A few low spots hold water even before sweeping. Only the clean surface
	// reflects the full sky. Footprint shade masks it immediately under sacks.
	float pool = max(puddle, 0.37 * wetness * smoothstep(0.59, 0.71, pn));
	float sky = (0.68 * pool + 0.096 * damp) * (1.0 - contact) * (1.0 - 0.82 * seam) * (1.0 - moss);
	// While the block still has junk, silt clouds its pools: a swept spot beside the dirt would
	// otherwise shine like spilled paint. The full mirror comes back as the block gets clean.
	sky *= 1.0 - 0.68 * smoothstep(0.04, 0.4, v_junk);
	float mirror = smoothstep(0.035, 0.35, pool) * (1.0 - smoothstep(20.0, 38.0, length(VERTEX)));
	if (mirror_roofs && mirror > 0.001 && sky > 0.002) {
		// The town basis is orthonormal, including sites on the far side
		// of the globe. The mirrored direction returns to local metres.
		vec3 ray = (mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL)) * mat3(MODEL_MATRIX);
		float building = skyline(UV, ray);
		sky *= mix(1.0, mix(1.63, 0.30, building), mirror);
	}
	EMISSION = street_reflection(VIEW, NORMAL, INV_VIEW_MATRIX, sky * (forecourt ? 0.48 : 1.0));
	ROUGHNESS = mix(rough, 0.335 + 0.11 * (1.0 - close), puddle);
	// Repaired lanes are much flatter. Soften the low sun's hotspot there
	// without dimming the sky in pools or changing the paint itself.
	float grazing = pavement_horizon.a * pavement_sun.w;
	float horizon = 1.0 - smoothstep(0.12, 0.42, dot(VIEW, NORMAL));
	float sheen_floor = mix(0.52, 0.355, puddle) + 0.12 * grazing + 0.34 * horizon;
	ROUGHNESS = max(ROUGHNESS, sheen_floor);
	ROUGHNESS = mix(ROUGHNESS, 0.94, moss);
	SPECULAR = mix(0.29, 0.42, puddle) * (1.0 - 0.63 * lies) * (1.0 - 0.72 * contact);
	// Resolve the damp gravel as a broad sheen under the low sun.
	NORMAL_MAP = texture(surf_nrm, p * tex_scale, 1.15).rgb;
	NORMAL_MAP.xy += slab_slope;
	NORMAL_MAP_DEPTH = (1.0 - puddle) * mix(0.46, 0.36, dirty) * close * (1.0 - 0.35 * damp);
	NORMAL_MAP_DEPTH *= 1.0 - 0.74 * v_repair;
	if (forecourt) {
		// Chalky concrete stays matte at the grazing angle of the morning sun.
		SPECULAR *= 0.55;
		ROUGHNESS = max(ROUGHNESS, 0.62);
		NORMAL_MAP_DEPTH *= 0.45;
	}
}
