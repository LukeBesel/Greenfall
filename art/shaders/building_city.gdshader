shader_type spatial;
// One material for all procedural city buildings (planet/building_detail.gd): merged meshes of
// facades, roofs, parapets, cornices, balconies, fire escapes, awnings and rooftop props.
// Vertex data picks the look:
//   COLOR.rgb  tint            COLOR.a  kind / 16 (see BuildingDetail.K_*)
//   UV.x       bay-grid offset of this face, so windows line up with the building's corner
//   UV.y       metres above the foot of this wall (dirt and ivy from the ground up; 100 = not a wall)
//   UV2.x      metres below the top of this wall (staining from the top down; 100 = not a wall)
//   UV2.y      flag bits (BuildingDetail.F_*) + wall material * 256 (0 red brick, 1 pale brick,
//              2 stone / render, 3 composite panels, 4 dark alloy panels, 5 weathered metal sheet)
// Everything else (windows, shopfronts, roof membrane, gravel, solar cells) is procedural from
// world position, so one draw call covers a whole block.
// [art3] Windows are openings with depth: the view ray is carried into the wall, so each window
// shows its reveal (jamb, sill, soffit), a frame and dark glass that mirrors the sky, or a broken
// hole with a room behind it, a metal sheet or louvres. Walls weather from the top, under the
// sills and from the ground up, and ivy climbs some of them (dry in a dirty town, green in a clean one).
render_mode diffuse_burley, specular_schlick_ggx;
// [orbD] Site frame on a walkable globe (identity on the flat game): "world" maths run in the
// nearest hub site's local metres, y up on its pad (planet/sites/site_manager.gd).
global uniform mat4 site_inv;
// [v3city] Town outskirts on the globe (planet/sites/town_outskirts.gd): each tile's mesh is built
// in its own ground frame (y up there), so the maths run in object space instead.
uniform bool local_space = false;

uniform sampler2D tex_red_brick : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_brick : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_concrete : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_red_brick : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_brick : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_concrete : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_roof : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

// [v6life] Streets wake up per block (planet/sites/town_life.gd): one texel per city block, R share
// of windows lit at dusk, G how clean the block is (grime fades, colour returns), B stage / 3
// (1: shop windows lit too), A repairs after the last cleanable cell. Outlying blocks
// share dusk lighting, but each of the four streets in a tile earns its own repairs.
uniform int street_repairs = 0;
uniform sampler2D life_tex : filter_nearest;
uniform float life_on = 0.0;
uniform vec3 life_flat = vec3(0.0);
uniform float life_night = 0.0;

const float FLOOR_H = 3.0;
const float BAY = 3.0;

varying vec3 wp;
varying vec3 wn;
varying vec3 vray;  // [art3] camera to surface, in the space of wp
varying flat float v_mend;  // 0 a ruin .. 1 mended: a MultiMesh's first custom number (planet/sites/hinterland.gd), 0 elsewhere
varying flat float v_salt;  // [art3] one whole number per building face (set per vertex, not interpolated)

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

#include "res://art/shaders/ivy_leaves.gdshaderinc"
#include "res://art/shaders/street_sky.gdshaderinc"

// Anti-aliased "inside [a, b]" for a cell coordinate.
float band(float x, float a, float b, float w) {
	return smoothstep(a - w, a + w, x) * (1.0 - smoothstep(b - w, b + w, x));
}

float lum(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

void vertex() {
	vec3 camw = INV_VIEW_MATRIX[3].xyz;
	v_salt = mod(floor(UV.x * 7.3 + 0.37), 61.0);
	v_mend = local_space ? INSTANCE_CUSTOM.x : 0.0;
	// Boards over a window go (BuildingDetail.F_GONE) and new glass comes (F_NEW) as a house is mended.
	int part = int(UV2.y + 0.5);
	if (((part & 65536) != 0 && v_mend > 0.5) || ((part & 131072) != 0 && v_mend <= 0.5)) {
		VERTEX = vec3(0.0);
	}
	wp = (site_inv * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((site_inv * MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vray = wp - (site_inv * vec4(camw, 1.0)).xyz;
	if (local_space) {
		wp = VERTEX;
		wn = NORMAL;
		vec3 d = camw - MODEL_MATRIX[3].xyz;
		vec3 mx = MODEL_MATRIX[0].xyz;
		vec3 my = MODEL_MATRIX[1].xyz;
		vec3 mz = MODEL_MATRIX[2].xyz;
		vray = VERTEX - vec3(dot(mx, d) / dot(mx, mx), dot(my, d) / dot(my, my), dot(mz, d) / dot(mz, mz));
	}
	// Tangent frame matching the world-projected texture coordinates used below.
	if (abs(NORMAL.y) > 0.7) {
		TANGENT = vec3(1.0, 0.0, 0.0);
		BINORMAL = vec3(0.0, 0.0, 1.0);
	} else if (abs(NORMAL.x) > abs(NORMAL.z)) {
		TANGENT = vec3(0.0, 0.0, sign(NORMAL.x));
		BINORMAL = vec3(0.0, -1.0, 0.0);
	} else {
		TANGENT = vec3(-sign(NORMAL.z), 0.0, 0.0);
		BINORMAL = vec3(0.0, -1.0, 0.0);
	}
}

// [art3] The wall behind the windows. p in metres on the face; far 0..1 fades fine lines out
// (a seam under a pixel wide only shimmers).
vec3 wall_albedo(int id, vec2 p, vec3 tint, float far, float repair, out vec3 nm, out float rough, out float metal) {
	vec3 c;
	rough = 0.9;
	metal = 0.0;
	nm = vec3(0.5, 0.5, 1.0);
	if (id == 0) {
		c = texture(tex_red_brick, p * 0.85).rgb;
		c = mix(vec3(lum(c)), c, 0.8) * 0.84 * tint;  // [art3] real brick size; old brick, not fresh orange
		nm = texture(nrm_red_brick, p * 0.85).rgb;
	} else if (id == 1) {
		c = texture(tex_brick, p * 0.8).rgb;
		c = mix(vec3(lum(c)), c, 0.45) * 0.98 * tint;
		nm = texture(nrm_brick, p * 0.8).rgb;
	} else if (id == 2) {
		// Stone or render: coursed blocks with a pour line every 0.75 m, each block its own tone.
		c = texture(tex_concrete, p * 0.2).rgb;
		c = mix(vec3(lum(c)), c, 0.15) * 1.25 * tint;
		nm = texture(nrm_concrete, p * 0.2).rgb;
		vec2 q = vec2(p.x / 1.5, p.y / 0.75);
		q.x += 0.5 * mod(floor(q.y), 2.0);
		vec2 pw = fwidth(q) + vec2(0.006, 0.012);
		float joint = 1.0 - band(fract(q.x), 0.0, 1.0, pw.x) * band(fract(q.y), 0.0, 1.0, pw.y);
		c *= 1.0 - joint * 0.3 * (1.0 - far);
		c *= 0.9 + 0.2 * h21(floor(q));
	} else {
		// Cladding: composite panels (3), dark alloy panels (4) or standing-seam metal sheet (5).
		vec2 ps = id == 5 ? vec2(0.6, 3.0) : (id == 4 ? vec2(1.0, 1.5) : vec2(1.5, 1.0));
		vec2 q = p / ps;
		if (id == 3) {
			q.x += 0.5 * mod(floor(q.y), 2.0);
		}
		vec2 pid = floor(q);
		vec2 pf = fract(q);
		vec2 pw = fwidth(q) + vec2(0.006) / ps;
		float seam = 1.0 - band(pf.x, 0.0, 1.0, pw.x * 1.2) * band(pf.y, 0.0, 1.0, pw.y * 1.2);
		float hp = h21(pid + 17.3);
		float grain = lum(texture(tex_concrete, p * 0.37).rgb);
		c = tint * (0.9 + 0.2 * hp) * (0.72 + 0.6 * grain);
		// A few panels were swapped for primer-grey ones, a few have dropped off (dark substrate, rails).
		float odd = step(0.93, hp) * float(id != 5) * (1.0 - repair);
		c = mix(c, vec3(0.42, 0.43, 0.44) * (0.75 + 0.5 * grain), odd * 0.8);
		float gone = step(hp, 0.035) * float(id != 5) * (1.0 - repair);
		float rail = step(0.5, fract(pf.y * 3.0 + 0.25));
		c = mix(c, vec3(0.07, 0.065, 0.06) + vec3(0.1, 0.085, 0.07) * rail * (1.0 - far), gone);
		rough = mix(id == 3 ? 0.62 : 0.42, 0.78, hp * hp);
		metal = id == 3 ? 0.0 : (id == 4 ? 0.55 : 0.35);
		if (id == 5) {
			// Sheet metal: streaks down the sheet, rust blooming from the seams.
			float st = vnoise(vec2(p.x * 7.0, p.y * 0.35));
			c *= mix(0.82 + 0.3 * st, 1.0, repair);
			float rust = smoothstep(0.6, 0.9, vnoise(p * vec2(1.3, 0.5) + 31.0) * (0.8 + 0.5 * seam)) * (1.0 - repair);
			c = mix(c, vec3(0.33, 0.17, 0.09) * (0.7 + 0.6 * grain), rust * 0.75);
			rough = mix(rough, 0.92, rust);
			metal *= 1.0 - rust;
		}
		c *= 1.0 - seam * 0.5 * (1.0 - far);
		rough = mix(rough, 0.95, max(seam * (1.0 - far), gone));
		metal *= 1.0 - gone;
		nm = mix(vec3(0.5, 0.5, 1.0), texture(nrm_concrete, p * 0.37).rgb, 0.35);
	}
	return c * (1.0 + 0.13 * repair);
}

// [art3] A dark room seen through a hole: the ray carried on to the floor, the ceiling or the back wall.
vec3 room(vec2 f, vec2 slope, vec2 cs, float seedv) {
	vec2 g = f + slope * 2.6 / cs;
	vec3 c = vec3(0.028, 0.026, 0.024);
	c = mix(c, vec3(0.085, 0.075, 0.065), step(g.y, 0.04));  // dusty floor
	c = mix(c, vec3(0.045, 0.043, 0.04), step(0.9, g.y));   // ceiling
	c *= 0.6 + 0.8 * h21(vec2(seedv, 3.3));
	return c;
}

// The shutter can open on a block swept entirely by the crew. Its daylight
// comes back with the clean share. The lamps still need the planted stage.
const vec3 SHOP_LIGHT = vec3(1.58, 1.24, 0.96);

float shutter_lift(vec3 life) {
	return life_on * smoothstep(0.62, 0.99, life.g);
}

// Return to the plain room once a jar would be narrower than two pixels.
float stock_detail(float pixel) {
	return 1.0 - smoothstep(0.036, 0.12, pixel);
}

// Reglaze a bay at a time from the street up. The block clock also runs
// backwards if a clean cell is lost. Each bay retraces the same path.
float refit(float repair, float storey, float bay) {
	float start = 0.40 * smoothstep(0.0, 7.0, storey) + 0.24 * bay;
	return smoothstep(start, start + 0.36, repair);
}

// A glazed pot and three leaves behind the sash, in metres above the sill.
// Alpha masks the light behind the pot at night. Cull with the shop stock.
vec4 sill_plant(vec2 p, float width, float seedv, float aa) {
	float variety = fract(seedv * 13.71);
	float x = 0.25 + 0.14 * variety;
	p.x -= width * (seedv < 0.5 ? x : 1.0 - x);
	p.y *= 0.83 + 0.48 * seedv;
	float rim = band(p.y, 0.20, 0.25, aa);
	float pot = band(p.y, 0.04, 0.25, aa)
		* (1.0 - smoothstep(0.09 - aa, 0.09 + aa, abs(p.x) - 0.17 * p.y - rim * 0.022));
	vec2 leaf = vec2(abs(p.x), p.y - 0.23);
	float slope = 0.92 + sign(p.x) * (variety - 0.5);
	float side = length(vec2(leaf.x - 0.13, (leaf.y - slope * leaf.x) * 1.8));
	float bud = length(vec2((p.x - 0.29 * leaf.y * (seedv - 0.5)) * 2.6, leaf.y - 0.13 - 0.1 * variety));
	float plant = 1.0 - smoothstep(0.16 - aa, 0.16 + aa, min(side, bud));
	vec3 green = mix(vec3(0.075, 0.22, 0.16), vec3(0.42, 0.65, 0.26), smoothstep(0.26, 0.56, p.y));
	green *= 0.8 + 0.27 * step(bud, side) + 0.23 * variety;
	vec3 clay = variety < 0.4 ? vec3(0.75, 0.64, 0.43) : vec3(0.59, 0.25, 0.13);
	clay *= 0.86 + 0.34 * rim - 1.2 * p.x;
	return vec4(mix(green, clay, pot), max(pot, plant));
}

// Inside a shop, in metres from its recessed glass. A deeper wall and a
// nearer dresser slide past one another as the camera walks along the row.
// Used by both the modular glass backings and the outer blocks' drawn panes.
vec3 shop_interior(vec2 pane, vec2 slope, float aa, float stocked) {
	vec2 wall = pane + slope * 1.36;
	vec2 p = pane + slope * 0.35;
	float bay = floor(p.x / BAY);
	float stain = h21(vec2(bay, v_salt));
	// Reuse the building's brick and stone maps. The view-dependent branch
	// below the awning can't rely on derivatives spanning a neighbouring wall.
	float lod = log2(max(1.0, aa * 1100.0));
	vec3 brick = textureLod(tex_brick, wall * 0.79, lod + 0.6).rgb;
	float patina = lum(textureLod(tex_concrete, p * vec2(0.82, 0.33), lod).rgb);
	float sun = 1.0 - smoothstep(0.1, 1.7, abs(mod(wall.x + 0.2 * wall.y, BAY) - 1.5));
	vec3 wood = mix(vec3(0.18, 0.12, 0.085), vec3(0.079, 0.14, 0.134), step(0.5, stain));
	vec3 c = mix(vec3(0.1, 0.081, 0.062), vec3(0.42, 0.34, 0.24), sun);
	c *= (0.55 + 0.85 * brick) * (0.5 + 0.5 * smoothstep(0.65, 1.75, wall.y));

	// Two dusty shelves with gaps between what was left behind. Vary the
	// shoulder, neck, paper label and glaze by slot, never by pixel. Some
	// shelves kept old clothbound volumes instead of jars.
	float deck = 0.63 + 0.26 * stain;
	float pitch = 0.49 + 0.14 * h21(vec2(bay + 1.4, v_salt));
	float row = step(deck + pitch - 0.09, p.y);
	float above = p.y - (deck + pitch * row);
	bool books = h21(vec2(bay + 3.7, v_salt + row)) < 0.39;
	float count = books ? 19.0 : 10.0;
	float slot = fract(p.x / BAY) * count;
	vec2 id = vec2(bay * count + floor(slot), v_salt + row);
	float shape = h21(id);
	float finish = h21(id + 23.1);
	float x = (fract(slot) - 0.5) * BAY / count;
	float height = 0.16 + 0.25 * shape;
	float neck = smoothstep(height * 0.55, height * 0.75, above);
	float radius = books ? 0.068 : mix(0.118 - 0.035 * shape, 0.037, neck * step(0.39, shape));
	float body = band(x, -radius, radius, aa) * band(above, 0.0, height, aa);
	vec3 glaze = mix(vec3(0.69, 0.30, 0.14), vec3(0.12, 0.41, 0.39), step(0.36, finish));
	glaze = mix(glaze, vec3(0.76, 0.65, 0.47), step(0.72, finish));
	if (books) {
		glaze = mix(glaze * 0.74, vec3(0.75, 0.54, 0.29), band(height - above, 0.042, 0.058, aa));
		glaze *= 0.55 + 0.45 * band(x, -0.058, 0.046, aa);
	} else {
		glaze = mix(glaze, vec3(0.85, 0.71, 0.52), 0.84 * band(above, 0.058, 0.14, aa) * step(0.4, shape));
		glaze = mix(glaze, wood, smoothstep(height - 0.046 - aa, height - 0.038 + aa, above));
		glaze *= 0.32 + 0.68 * smoothstep(-radius, radius, x);
		glaze += vec3(0.22, 0.18, 0.14) * band(x, radius * 0.42, radius * 0.72, aa);
	}
	// A shutter lifting on the next block reveals its stock bay by bay.
	float ready = smoothstep(finish * 0.7, finish * 0.7 + 0.3, stocked);
	c = mix(c, glaze, body * step(books ? 0.09 : 0.28, shape) * ready);
	float contact = min(abs(p.y - deck), abs(p.y - deck - pitch + 0.03));
	c *= 0.45 + 0.55 * smoothstep(0.02, 0.115, contact);
	// Cupboard doors sit just in front of the jars. Recessed panels, a worn
	// pull and a deep shadow below the worktop anchor them to the shop floor.
	vec2 door = pane + slope * 0.23;
	float dx_door = abs(mod(door.x, 0.75) - 0.375);
	float panel = band(dx_door, -0.1, 0.31, aa) * band(door.y, 0.093, deck - 0.17, aa);
	vec3 timber = wood * (0.65 + 0.35 * smoothstep(0.025, 0.072, door.y)) * (1.0 - 0.42 * panel);
	timber *= 0.45 + 0.55 * smoothstep(0.06, 0.18, deck - door.y);
	timber = mix(timber, vec3(0.56, 0.36, 0.16), band(dx_door, -0.1, 0.071, aa) * band(door.y, deck - 0.255, deck - 0.222, aa));
	c = mix(c, timber, 1.0 - smoothstep(-0.052 - aa, -0.052 + aa, p.y - deck));
	c = mix(c, vec3(0.45, 0.28, 0.14), band(above, -0.056, 0.0, aa));
	float post = abs(mod(p.x, BAY) - 1.5);
	c = mix(c, wood * 0.65, smoothstep(1.41 - aa, 1.41 + aa, post));
	c *= 0.69 + 0.49 * patina;
	// An old enamel pendant hangs above the stock, clear of the top shelf.
	vec2 lamp = pane + slope * 0.67;
	float hang = h21(vec2(floor(lamp.x / BAY), v_salt + 0.8));
	float dx = abs(mod(lamp.x, BAY) - (1.12 + 0.76 * hang));
	float dy = lamp.y - (1.97 + 0.49 * hang);
	float shade = band(dy, 0.0, 0.132, aa) * (1.0 - smoothstep(0.2 - aa, 0.2 + aa, dx + 6.0 * dy * dy));
	float cord = (1.0 - smoothstep(0.013 - aa, 0.013 + aa, dx)) * step(0.12, dy);
	c = mix(c, vec3(0.08, 0.14, 0.124), max(shade, cord));
	float bulb = 1.0 - smoothstep(0.059 - aa, 0.059 + aa, length(vec2(dx, dy)));
	// Before cleanup, light coming from the street only reaches the empty
	// edges of the cupboards and the enamel pendant above them.
	c = mix(c, vec3(0.72, 0.62, 0.46), bulb * stocked);
	return c * mix(vec3(0.45, 0.51, 0.54), vec3(1.0), stocked);
}

void fragment() {
	int kind = int(COLOR.a * 16.0);
	int flags = int(UV2.y + 0.5);
	int tex_id = (flags >> 8) & 7;
	vec3 tint = COLOR.rgb;
	vec3 n = normalize(wn);
	bool top = n.y > 0.7;
	bool side_x = abs(n.x) > abs(n.z);
	vec2 fp = top ? wp.xz : vec2((side_x ? wp.z : wp.x) + UV.x, wp.y);
	float h_base = UV.y;   // metres above the wall's foot
	float h_top = UV2.x;   // metres below the wall's top
	// Detached houses follow the slope independently within a merged tile.
	// Anchor openings to each wall's foot so a hill cannot shear a window.
	bool house = local_space && !top && (flags & 32768) != 0;
	if (house && kind == 0) {
		fp.y = h_base;
	} else if (house && kind == 1) {
		// Half-metre stone courses start under the sill, even on a steep bank.
		fp = vec2(fp.x, -h_top) * 1.5;
	}
	float dist = length(vray);
	vec2 fwp = fwidth(fp);
	float far = smoothstep(0.012, 0.06, max(fwp.x, fwp.y));  // 0 near .. 1 where a 3 cm line is under a pixel
	vec3 alb = tint;
	vec3 nm = vec3(0.5, 0.5, 1.0);
	float rough = 0.9;
	float metal = 0.0;
	float spec = 0.4;
	vec3 life = life_flat;  // [v6life]
	float repair = 0.0;
	if (life_on > 0.5) {
		vec4 block = texture(life_tex, (floor(wp.xz / 36.0 + 0.5) + 8.5) / 16.0);
		life = block.rgb;
		repair = block.a;
	} else if (local_space) {
		// The tile origin sits at the centre of its southeast block.
		vec2 side = step(vec2(-18.0), wp.xz);
		repair = float((street_repairs >> int(side.x + 2.0 * side.y)) & 1);
		// Ivy on a completed street can grow in before the rest of town.
		life.g = max(life.g, repair);
		repair = max(repair, v_mend);
		life.g = max(life.g, 0.6 * v_mend);
	}
	float dirty = (1.0 - 0.75 * life.g) * (1.0 - repair);
	vec3 emi = vec3(0.0);

	if (kind == 0 || kind == 1) {
		// Facade (with windows) or plain wall.
		alb = wall_albedo(tex_id, fp, tint, far, repair, nm, rough, metal);
		// [art3] One whole number per building face. The hashes below only ever see whole numbers:
		// fed the interpolated UV itself they flipped from pixel to pixel (the old "dithered" windows).
		float salt = v_salt;
		float bh = h21(vec2(salt, 7.7));
		float damp = 0.0;
		if (!top) {
			// Wall UVs always increase along the street, but the tangent
			// reverses on the opposite face. Keep the lit edge of the mortar
			// on the same side as the light on either side of a building.
			if ((side_x ? n.x : -n.z) < 0.0) {
				nm.r = 1.0 - nm.r;
			}
			float weather = vnoise(fp * vec2(0.35, 0.15));
			float flecks = vnoise(fp * 2.7 + 5.0);
			alb *= mix(0.82 + 0.3 * weather, 1.0, life.g * 0.6);
			alb *= 0.94 + 0.12 * flecks;
			damp = smoothstep(0.43, 0.78, 0.74 * weather + 0.26 * flecks);
		}
		// The wharf roofs project over a deep upper course. Beyond the
		// directional shadow range keep the soft occlusion from the lip.
		if (house && kind == 1) {
			float cap = 1.0 - smoothstep(0.06, 0.32, h_top);
			float wet = smoothstep(0.18, 1.3, h_top) * damp * dirty;
			alb *= (0.96 - cap * 0.42) * (1.0 - 0.4 * wet);
		} else if ((flags & 16384) != 0) {
			float course = smoothstep(0.32, 1.24, h_top);
			float exposure = smoothstep(0.32, 8.3, h_base);
			alb *= (0.6 + 0.4 * course) * (0.8 + 0.3 * exposure);
		} else if (kind == 0 && !top && tex_id <= 2 && h_base < 99.0) {
			// Sky light reaches the upper bricks. The street stays cooler,
			// with old damp patches below the coping and by the pavement.
			float lip = 1.0 - smoothstep(0.39, 1.18 + 0.58 * damp, h_top);
			float base = 1.0 - smoothstep(0.12, 4.4 + 2.1 * bh, h_base);
			float stain = damp * dirty * (0.10 + 0.33 * lip + 0.22 * base);
			alb *= (1.06 - 0.34 * lip - 0.25 * base) * (1.0 - stain);
			alb *= mix(vec3(1.0), vec3(0.89, 0.95, 1.03), base);
		}
		vec3 wall = alb;
		float glass_m = 0.0;  // how much of this fragment is the window pane
		if (kind == 0 && !top) {
			bool shop = (flags & 1) != 0 && fp.y < FLOOR_H;
			bool ribbon = (flags & 2) != 0;
			bool curtain = (flags & 128) != 0;
			bool ruin = (flags & 2048) != 0;
			// On taller tenements the common stair rises through a stack of tall
			// lights. Choose by whole 3 m bay, before splitting domestic pairs.
			bool masonry = tex_id <= 2 && !ribbon && !curtain && !shop;
			bool upper = masonry && fp.y >= FLOOR_H && h_base + h_top > 10.5;
			bool stair = upper && mod(floor(fp.x / BAY) + salt, 5.0) < 1.0;
			bool pairs = !shop && !ribbon && !curtain && !stair && bh < 0.38;
			vec2 cs = vec2(pairs ? BAY * 0.5 : BAY, FLOOR_H);
			vec2 cell = fp / cs;
			vec2 id = floor(cell);
			vec2 f = fract(cell);
			// BAY changes at the stair and shop jambs. Filter in metres so the
			// change of grid cannot widen the filter across the corner.
			vec2 aa = fwp * 0.75 / cs;
			float r = h21(id + salt);
			float fitted = refit(repair, id.y, r);
			// The opening in the wall (cell units) and how deep the pane sits (metres).
			vec2 o0 = vec2(0.2, 0.27);
			vec2 o1 = vec2(0.8, 0.83);
			float depth = 0.32;
			if (shop) {
				o0 = vec2(0.07, 0.04);
				o1 = vec2(0.93, 0.72);
				depth = 0.45;
			} else if (curtain) {
				o0 = vec2(-1.0, 0.2);
				o1 = vec2(2.0, 0.97);
				depth = 0.1;
			} else if (ribbon) {
				o0 = vec2(-1.0, 0.4);
				o1 = vec2(2.0, 0.84);
				depth = 0.24;
			} else if (stair) {
				o0 = vec2(0.27, 0.12);
				o1 = vec2(0.73, 0.89);
				depth = 0.41;
			} else if (pairs) {
				o0 = vec2(0.24, 0.2);
				o1 = vec2(0.76, 0.86);
			} else if (bh > 0.72) {
				o0 = vec2(0.12, 0.3);
				o1 = vec2(0.88, 0.8);
			}
			// A ruined building has lost whole bays of its skin: the frame and the rooms show.
			float blown = 0.0;
			if (ruin && !shop && fitted < 1.0 && h21(floor(cell / vec2(pairs ? 2.0 : 1.0, 1.0)) * 0.37 + salt + 2.0) < 0.2) {
				o0 = mix(vec2(pairs ? -1.0 : 0.07, 0.1), o0, fitted);
				o1 = mix(vec2(pairs ? 2.0 : 0.93, 0.98), o1, fitted);
				depth = mix(0.5, depth, fitted);
				blown = 1.0 - fitted;
			}
			// Some ground-floor bays are solid masonry. Mask their opening
			// and trim together, keeping the pane's UV divisor nonzero.
			// Short residential walls can lose every window in this lottery.
			float bay = (!house && fp.y < FLOOR_H && !shop && !ribbon && !curtain && h21(id + 7.0) < 0.4) ? 0.0 : 1.0;
			// The view ray carried `depth` into the wall.
			vec3 e = normalize(vray);
			vec3 tng = side_x ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
			vec2 slope = vec2(dot(e, tng), e.y) / max(-dot(e, n), 0.22);
			vec2 f2 = f + slope * depth / cs;
			float open_m = bay * band(f.x, o0.x, o1.x, aa.x) * band(f.y, o0.y, o1.y, aa.y);
			float pane = band(f2.x, o0.x, o1.x, aa.x) * band(f2.y, o0.y, o1.y, aa.y);
			glass_m = open_m * pane;
			float reveal = open_m * (1.0 - pane);
			// Reveal: soffit in shade, jambs half lit, the sill's top dusty and bright.
			float rs = f2.y > o1.y ? 0.36 : (f2.y < o0.y ? 1.0 : 0.6);
			vec3 rev = wall * rs;
			if (f2.y < o0.y) {
				rev = mix(rev, vec3(0.5, 0.47, 0.42), 0.45 * dirty);
			}
			alb = mix(alb, rev, reveal);
			// Stone sill (a pale lip with its shadow under it) and a lintel over the head.
			vec2 px = vec2(0.03, 0.03) / cs;
			float in_x = bay * band(f.x, o0.x - px.x * 2.0, o1.x + px.x * 2.0, aa.x) * (1.0 - blown);
			float sill = in_x * band(f.y, o0.y - px.y * 3.0, o0.y, aa.y);
			float sill_sh = in_x * band(f.y, o0.y - px.y * 6.0, o0.y - px.y * 3.0, aa.y);
			float lintel = in_x * band(f.y, o1.y, o1.y + px.y * (tex_id <= 2 ? 6.0 : 2.0), aa.y) * float(!curtain);
			vec3 trim_c = mix(wall, vec3(0.6, 0.58, 0.54), 0.7) * (0.85 + 0.25 * vnoise(fp * 5.0));
			trim_c = mix(trim_c, vec3(0.84, 0.79, 0.66), fitted * 0.67);
			if (upper && blown < 1.0) {
				// Recessed brickwork between two pale stone uprights. The
				// projecting string course returns along the apartments.
				if (stair) {
					float x = abs(f.x - 0.5);
					float inset = 1.0 - smoothstep(0.26 - aa.x, 0.26 + aa.x, x);
					float pier = band(x, 0.26, 0.38, aa.x);
					alb *= 1.0 - 0.37 * inset * (1.0 - open_m) * (1.0 - blown);
					alb = mix(alb, trim_c, pier * 0.86 * (1.0 - blown));
				} else if (mod(id.y, 4.0) < 1.0) {
					float course = band(f.y, 0.045, 0.13, aa.y);
					alb *= 1.0 - 0.46 * band(f.y, 0.0, 0.045, aa.y) * (1.0 - blown);
					alb = mix(alb, trim_c, course * 0.85 * (1.0 - blown));
				}
			}
			float trim_m = max(sill, lintel) * (1.0 - open_m);
			alb = mix(alb, trim_c, trim_m);
			alb *= 1.0 - 0.45 * sill_sh * (1.0 - open_m) * (1.0 - sill);
			// The pane plane: frame, mullions, then what fills the hole.
			vec2 span = o1 - o0;
			vec2 u = (f2 - o0) / span;  // 0..1 over the opening
			float strip = 0.0;
			if (ribbon || curtain) {
				float k = curtain ? 2.0 : 3.0;
				strip = floor(f2.x * k);
				u.x = fract(f2.x * k);
				span.x = 1.0 / k;
			}
			vec2 um = u * span * cs;  // metres from the opening's corner
			vec2 sm = span * cs;
			vec2 aam = aa * cs;
			float fw = shop ? 0.08 : 0.06;
			float inner = band(um.x, fw, sm.x - fw, aam.x) * band(um.y, fw, sm.y - fw, aam.y);
			float mull = 0.0;
			bool cross = !ribbon && !curtain && !shop && sm.x > 1.2;
			if (cross) {
				mull = 1.0 - smoothstep(0.02, 0.03 + aam.x, abs(um.x - sm.x * 0.5));
			}
			float bar_y = sm.y * (stair ? 0.5 : (curtain ? 0.35 : 0.62));
			if (shop) {
				// Tall shop windows carry a narrow rail and three lights
				// above it. Keep the display uninterrupted below the rail.
				bar_y = sm.y * 0.76;
				float stile = abs(fract(u.x * 3.0 + 0.5) - 0.5) * sm.x / 3.0;
				mull = (1.0 - smoothstep(0.013 - aam.x, 0.021 + aam.x, stile)) * step(bar_y, um.y);
				mull = max(mull, 1.0 - smoothstep(0.024 - aam.y, 0.033 + aam.y, abs(um.y - bar_y)));
				mull *= 1.0 - smoothstep(0.04, 0.13, max(aam.x, aam.y));
			} else {
				mull = max(mull, 1.0 - smoothstep(0.018, 0.028 + aam.y, abs(um.y - bar_y)));
			}
			float frame_m = max(1.0 - inner, mull * inner) * (1.0 - blown);
			vec3 frame_c = h21(vec2(bh, 5.0)) < 0.55 ? vec3(0.085, 0.09, 0.095) : vec3(0.5, 0.49, 0.45);
			if (stair) {
				frame_c = vec3(0.07, 0.145, 0.14);
			}
			// One enamel per facade, with cream masonry around each opening.
			float finish_id = fract(bh + 0.42 * float(tex_id));
			vec3 enamel = finish_id < 0.36 ? vec3(0.075, 0.38, 0.39) :
				(finish_id < 0.68 ? vec3(0.53, 0.215, 0.12) : vec3(0.18, 0.36, 0.51));
			frame_c = mix(frame_c, enamel, fitted * 0.86);
			// Per pane.
			vec2 pid = id * 4.0 + vec2((cross ? step(sm.x * 0.5, um.x) : 0.0) + strip * 0.37, step(bar_y, um.y));
			float hpn = h21(pid + salt + 1.3);
			// Glass: dark, mirror-like, dust settled low on the pane; each pane tilts a little.
			vec3 g = mix(vec3(0.23, 0.28, 0.33), vec3(0.34, 0.36, 0.33), hpn);
			float gr = 0.06;
			float gm = 0.82;
			vec3 gn = vec3(0.5 + (h21(pid + 1.7) - 0.5) * 0.09, 0.5 + (h21(pid + 2.9) - 0.5) * 0.07, 1.0);
			float dust = (1.0 - smoothstep(0.0, 0.9, u.y)) * (0.35 + 0.65 * vnoise(um * 3.0 + id * 3.1)) * dirty;
			dust = max(dust, smoothstep(0.55, 0.9, vnoise(um * 1.3 + id * 5.7)) * 0.55 * dirty);
			g = mix(g, vec3(0.36, 0.34, 0.3), dust * 0.75);
			gr = mix(gr, 0.55, dust);
			gm = mix(gm, 0.15, dust);
			float alive = 1.0;  // can light up at night
			float rr = ruin ? r * 0.55 : r;
			float stocked = max(fitted, shutter_lift(life));
			if (shop) {
				// Jammed roller doors leave different amounts of the display exposed. They
				// roll up as the block clears. Suppress subpixel slats in the distance.
				float lift = mix(0.31 * h21(id + 8.6), 1.06, max(stocked, smoothstep(0.67, 1.0, life.b)));
				float from_edge = um.y - lift * sm.y;
				float shutter = step(0.62, r) * smoothstep(-0.01 - aam.y, 0.01 + aam.y, from_edge);
				float ribs = cos(from_edge * 57.12) * (1.0 - smoothstep(0.022, 0.075, aam.y));
				vec3 sl = vec3(0.34, 0.35, 0.35) * (0.86 + 0.14 * ribs) * (0.85 + 0.3 * vnoise(um * vec2(0.6, 4.0) + id));
				sl = mix(sl, vec3(0.3, 0.17, 0.1), smoothstep(0.55, 0.8, vnoise(um * vec2(1.5, 0.6) + id * 9.0)) * 0.6);
				sl *= 0.58 + 0.42 * smoothstep(0.085 - aam.y, 0.1 + aam.y, from_edge);
				g = mix(g, sl, shutter);
				gr = mix(gr, 0.7, shutter);
				gm = mix(gm, 0.3, shutter);
				gn = mix(gn, vec3(0.5, 0.5, 1.0), shutter);
				alive = 1.0 - shutter;
				// Worn, painted sash with a narrow sunlit lip. Roller doors
				// hang in front of the transom, including its glazing bars.
				frame_m = mix(mull * alive, 1.0, 1.0 - inner);
				float brass = band(um.y - bar_y, 0.012, 0.033, aam.y) * alive;
				frame_c = mix(vec3(0.053, 0.11, 0.111), vec3(0.145, 0.078, 0.048), step(0.6, bh));
				frame_c = mix(frame_c, enamel * 0.74, fitted);
				frame_c = mix(frame_c, vec3(0.49, 0.37, 0.21), brass);
				// The sky probe sees no other buildings. Suppress its bright
				// ground image where there should be a glimpse into the shop.
				float bevel = min(min(um.x, sm.x - um.x), min(um.y, sm.y - um.y));
				float rim = 1.0 - smoothstep(0.064, 0.24, bevel);
				g *= 1.0 - (0.42 + 0.24 * rim) * alive;
				gm *= 1.0 - 0.68 * alive;
				gr = mix(gr, 0.19 + 0.32 * dust, alive);
			} else if (blown > 0.0) {
				g = room(f, slope, cs, r);
				// The frame of the building: a slab edge in the gap.
				g = mix(g, wall * 0.55, 1.0 - smoothstep(0.05, 0.07 + aa.y, u.y));
				gr = 1.0;
				gm = 0.0;
				gn = vec3(0.5, 0.5, 1.0);
				alive = 0.0;
			} else if (fitted < 1.0 && rr < 0.17) {
				// Broken: shards cling to the frame, the room behind is dark.
				float ed = min(min(um.x, sm.x - um.x), min(um.y, sm.y - um.y));
				float hole = smoothstep(-0.03, 0.03, ed - 0.04 - 0.5 * vnoise(um * 3.1 + id * 7.0) * (0.4 + r * 4.0));
				g = mix(g, room(f, slope, cs, r), hole);
				gr = mix(gr, 1.0, hole);
				gm *= 1.0 - hole;
				alive = 0.0;
			} else if (fitted < 1.0 && rr < 0.3) {
				// Boarded or sheeted over: weathered planks on old walls, metal plate on new ones.
				bool planks = tex_id <= 1;
				float lines = planks ? fract(um.x / 0.22) : fract(um.y / (sm.y * 0.5));
				float gap = 1.0 - band(lines, 0.04, 0.96, planks ? aam.x / 0.22 + 0.01 : aam.y / sm.y * 2.0 + 0.005);
				vec3 pl = vec3(0.36, 0.28, 0.2) * (0.7 + 0.5 * h21(vec2(floor(um.x / 0.22), id.x + id.y * 7.0))) * (0.8 + 0.3 * vnoise(um * vec2(9.0, 1.2)));
				vec3 sh = mix(vec3(0.33, 0.33, 0.32), vec3(0.26, 0.29, 0.31), h21(id + 9.0)) * (0.8 + 0.4 * vnoise(um * 2.2 + id));
				sh = mix(sh, vec3(0.34, 0.18, 0.1), smoothstep(0.45, 0.8, vnoise(um * vec2(2.5, 0.9) + id * 3.0)) * 0.7);
				g = planks ? pl : sh;
				g *= 1.0 - gap * 0.55 * (1.0 - far);
				gr = planks ? 0.92 : 0.75;
				gm = planks ? 0.0 : 0.25;
				gn = vec3(0.5, 0.5, 1.0);
				alive = 0.0;
			} else if (fitted < 1.0 && rr > 0.88) {
				// Paired louvred shutters with painted rails and stiles.
				float slat = fract(um.y / 0.09);
				float stile = min(min(um.x, sm.x - um.x), abs(um.x - sm.x * 0.5));
				float panel = smoothstep(0.06 - aam.x, 0.08 + aam.x, stile) * band(um.y, 0.1, sm.y - 0.1, aam.y);
				vec3 paint = mix(vec3(0.12, 0.27, 0.27), vec3(0.44, 0.26, 0.16), h21(vec2(bh, 9.1)));
				g = paint * mix(1.08, 0.82 + (slat - 0.5) * 0.53 * (1.0 - far), panel) * (0.85 + 0.25 * hpn);
				gr = 0.7;
				gm = 0.0;
				gn = vec3(0.5, 0.5, 1.0);
				alive = 0.0;
			}
			// Refit all pane properties together, including the room light.
			// Hold the original damage choice steady until it has faded out.
			if (fitted > 0.0 && !shop) {
				vec3 clear = mix(vec3(0.10, 0.20, 0.25), vec3(0.34, 0.48, 0.55), smoothstep(0.06, 0.97, u.y));
				g = mix(g, clear * (0.88 + 0.24 * hpn), fitted);
				gr = mix(gr, 0.23, fitted);
				gm = mix(gm, 0.52, fitted);
				gn = mix(gn, vec3(0.5, 0.5, 1.0), fitted);
				alive = mix(alive, 1.0, fitted);
			}
			// The head of the reveal shades the top of the pane.
			g *= mix(0.55, 1.0, smoothstep(0.0, 0.14, 1.0 - u.y));
			g = mix(g, frame_c, frame_m);
			gr = mix(gr, 0.5, frame_m);
			gm = mix(gm, 0.3, frame_m);
			if (shop) {
				// The sign band: a painted board, faded and peeling.
				float sign_b = band(f.x, 0.03, 0.97, aa.x) * band(f.y, 0.78, 0.94, aa.y);
				vec3 sign_c = mix(vec3(0.12, 0.17, 0.2), vec3(0.34, 0.13, 0.1), step(0.5, h21(id + 3.1)));
				sign_c = mix(sign_c, vec3(0.5, 0.46, 0.36), step(0.75, h21(id + 5.7)));
				sign_c = mix(sign_c, mix(sign_c * 1.42, enamel, 0.32), fitted);
				// Gilt lines and a stamped wheel on the fascia. The edge stays dark under
				// the raised lip, and the paint wears through across the artwork too.
				vec2 board = abs(f - vec2(0.5, 0.86)) * cs;
				float lines = band(board.x, 0.25, 1.31, aam.x) * band(board.y, 0.055, 0.095, aam.y);
				float wheel = band(length(board), 0.095, 0.16, max(aam.x, aam.y));
				sign_c = mix(sign_c, vec3(0.8, 0.65, 0.39), max(lines, wheel) * 0.88);
				sign_c *= 1.0 - 0.45 * smoothstep(0.18 - aam.y, 0.205 + aam.y, board.y);
				sign_c = mix(sign_c, wall * 0.7, smoothstep(0.45, 0.75, vnoise(fp * vec2(2.0, 6.0))) * 0.7 * dirty);
				alb = mix(alb, sign_c, sign_b);
				// [v6life] An awake, planted block: the open shops are lit inside and their sign bands glow.
				float open_k = smoothstep(0.8, 1.0, life.b) * life_night;
				vec3 light = vec3(1.0, 0.8, 0.52) * (0.55 + 0.35 * smoothstep(0.1, 0.6, f.y));
				float pixel = max(fwp.x, fwp.y);
				float display = stock_detail(pixel);
				if (display * glass_m * alive > 0.0) {
					vec3 stock = shop_interior(fp + slope * depth, slope, pixel * 0.63, stocked);
					float through = mix(0.64, 0.76, stocked) * display * alive * (1.0 - frame_m);
					g = mix(g, stock, through);
					gm *= 1.0 - through;
					light = mix(light, stock * SHOP_LIGHT, display);
				}
				emi += light * glass_m * alive * (1.0 - frame_m) * open_k;
				emi += sign_c * 2.0 * sign_b * open_k * 0.5;
			} else {
				// [v6life] Windows glow at dusk, more of them as the block wakes (each has its own
				// threshold, so they come on one by one); broken and boarded ones stay dark.
				float lit = step(1.0 - life.r, h21(id + 11.0 + salt)) * alive * life_night;
				vec3 wc = mix(vec3(1.0, 0.72, 0.36), vec3(0.75, 0.86, 1.0), step(0.86, h21(id + 4.4)));
				// A few drawn curtains sit a hand's breadth behind old sash
				// windows. Skim their pleats away before they become subpixel.
				float sash = glass_m * alive * (1.0 - frame_m);
				float covered = 0.0;
				float plant = 0.0;
				if (!ribbon && !curtain && sash > 0.0) {
					float fold = um.x + slope.x * 0.18;
					float side = min(fold, sm.x - fold);
					float drape = (0.10 + 0.29 * h21(id + 17.1)) * sm.x;
					drape *= 1.0 - 0.4 * fitted;
					drape *= 0.83 + 0.22 * u.y - 0.28 * sin(u.y * 3.14);
					covered = (1.0 - smoothstep(drape - aam.x, drape + aam.x, side))
						* step(0.32, h21(id + salt + 0.26));
					float pleat = cos(fold * 39.27) * (1.0 - far);
					vec3 cloth = mix(vec3(0.170, 0.122, 0.076), vec3(0.087, 0.131, 0.124), h21(id + 3.6));
					cloth *= 1.0 + 1.1 * fitted;
					g = mix(g, cloth * (1.0 + 0.38 * pleat), 0.89 * covered * sash);
					// Let neighbouring dark rooms read through the lower
					// glazing. The upper dome still reflects across the rail.
					float shadow = 1.0 - smoothstep(0.1, 0.8, u.y);
					gm *= 1.0 - sash * (0.43 * covered + 0.29 * shadow);
					g *= 1.0 - 0.28 * shadow * sash;
					float pixel = max(fwp.x, fwp.y);
					if (fitted > 0.0 && !stair && abs(r - 0.5) > 0.32 && pixel < 0.12) {
						vec4 pot = sill_plant(um + slope * 0.09, sm.x, r, pixel * 0.7);
						plant = pot.a * fitted * stock_detail(pixel);
						g = mix(g, pot.rgb, plant * sash);
						gm *= 1.0 - plant;
					}
				}
				emi += wc * sash * lit * (1.0 - 0.64 * covered) * (1.0 - 0.88 * plant)
					* (0.75 + 0.25 * smoothstep(0.0, 0.3, 1.0 - u.y));
				g = mix(g, g * 0.3, lit * (1.0 - frame_m));
				gm *= 1.0 - 0.7 * lit;
				// Old glass catches a strip of the street's sky between the opposite
				// rooftops and the cool upper dome. Reflect in world space so both
				// the site and the distant, tile-local houses face the same sun.
				float clear_pane = sash * pavement_zenith.a * (1.0 - life_night);
				if (clear_pane > 0.001) {
					vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
					float height = e.y + (hpn - 0.5) * mix(0.064, 0.018, far);
					float across = smoothstep(0.015, 0.105, height);
					float toward = smoothstep(0.42, 0.99, dot(ray, pavement_sun.xyz));
					float warmth = toward * pavement_sun.w * sqrt(pavement_horizon.a);
					vec3 sky = mix(pavement_horizon.rgb, pavement_zenith.rgb, smoothstep(0.11, 0.56, height));
					sky = mix(sky, vec3(1.0, 0.55, 0.23), warmth);
					// Glazing along the open river picks up more sky. Strong
					// amber needs a break in the cloud in the reflected direction.
					if ((flags & 16384) != 0) {
						float bank = smoothstep(28.0, 72.0, dist) * smoothstep(0.0, 0.16, pavement_horizon.a);
						float band_h = 1.0 - smoothstep(0.14, 0.45, height + (bh - 0.5) * 0.09);
						float cloud = bank * band_h;
						float amber = cloud * pavement_sun.w * (0.74 + 0.26 * toward);
						sky = mix(sky, vec3(1.0, 0.57, 0.24), amber * 0.9);
						sky *= 1.0 + (cloud * 0.18 + amber * 5.4) * smoothstep(0.56, 0.87, r);
					}
					float glaze = (0.31 + 0.17 * hpn + 0.94 * warmth) * (1.0 - dust * 0.91);
					emi += sky * (clear_pane * across * glaze) * (1.0 - 0.68 * plant);
				}
			}
			alb = mix(alb, g, glass_m);
			rough = mix(rough, gr, glass_m);
			metal = mix(metal, gm, glass_m);
			spec = mix(spec, shop ? 0.30 : 0.7, glass_m);
			nm = mix(nm, gn, max(glass_m, reveal));
			// Streaks under the sill: strongest at its ends, washing out a floor down.
			float below = (o0.y - f.y) * FLOOR_H;
			float col = vnoise(vec2(fp.x * 11.0, id.y * 3.0 + 1.0));
			float ends = max(1.0 - smoothstep(0.0, 0.08, abs(f.x - o0.x)), 1.0 - smoothstep(0.0, 0.08, abs(f.x - o1.x)));
			float streak = band(f.x, o0.x - 0.02, o1.x + 0.02, aa.x + 0.01) * step(0.0, below) * exp(-below * 1.6) * (0.25 + 0.75 * col) * (0.5 + 0.9 * ends);
			streak *= (0.3 + 0.7 * h21(id + 3.0)) * dirty * (1.0 - open_m) * (1.0 - sill) * bay;
			alb *= 1.0 - 0.5 * min(streak, 1.0);
			rough = mix(rough, 0.95, min(streak, 1.0) * 0.6);
			// A shadow line at each floor (slab edge) on masonry.
			if (tex_id <= 2 && !curtain) {
				alb *= 1.0 - (1.0 - smoothstep(0.0, aa.y * 2.0 + 0.012, abs(f.y - 0.012))) * 0.2 * (1.0 - glass_m);
			}
		}
		if (!top) {
			float keep = 1.0 - glass_m;
			// Rain has run down from the parapet for a lifetime: long dark tongues, short pale ones.
			float c1 = vnoise(vec2(fp.x * 1.3, 3.0));
			float c2 = vnoise(vec2(fp.x * 6.5, 9.0));
			float run = (1.0 - smoothstep(0.0, 0.6 + 7.0 * c1 * c1, h_top)) * (0.45 + 0.55 * c2);
			run += (1.0 - smoothstep(0.0, 0.35, h_top)) * 0.5;
			run = min(run, 1.0) * dirty * keep;
			alb = mix(alb, alb * vec3(0.5, 0.49, 0.44), run * 0.75);
			// Dirt climbs from the ground (and from every ledge a wall stands on).
			float gh = 0.5 + 2.6 * vnoise(vec2(fp.x * 0.7, 1.0));
			float grime = (1.0 - smoothstep(0.0, gh, h_base)) * dirty;
			grime = max(grime, (1.0 - smoothstep(0.0, 0.3, h_base)) * 0.9 * dirty);
			alb = mix(alb, vec3(0.17, 0.14, 0.11) * (0.7 + 0.6 * c2), grime * 0.6 * mix(1.0, 0.45, glass_m));
			rough = mix(rough, 0.97, max(run, grime) * 0.7);
			metal *= 1.0 - 0.7 * grime;
			// Ivy: climbs from the foot of some walls and hangs over some parapets. Mostly dry and
			// brown-green in a dirty town; a clean block's ivy is in leaf.
			if (tex_id <= 2 && h_base < 99.0) {
				// [greening] The ivy spreads as the block is cleaned (life.g, eased by TownLife): more
				// walls carry it, it climbs higher, its mass closes and more hangs from the parapets.
				// A dirty block keeps a few dry stems at the wall feet.
				float spread = life.g;
				float wall_k = h21(vec2(salt, 3.1));
				float reach = 1.0 + 13.0 * smoothstep(0.42, 0.9, vnoise(vec2(fp.x * 0.16, 5.0 + wall_k * 9.0))) * smoothstep(0.58, 0.68, wall_k + 0.32 * spread);
				reach *= mix(0.45, 1.15, spread);
				vec2 root = ivy_root(fp, h_base);
				float sprays = vnoise(root * 1.9 + 3.0);
				float body = vnoise(root * 0.4 + 13.0) * 0.7 + sprays * 0.3;
				float thin = 0.09 * (1.0 - spread);
				float iv = (1.0 - smoothstep(reach * 0.45, reach, h_base)) * smoothstep(0.38 + thin, 0.56 + thin, body);
				float hang = (0.6 + 3.2 * vnoise(vec2(fp.x * 0.45, 8.0)) * smoothstep(0.58, 0.68, fract(wall_k * 7.0) + 0.22 * spread)) * mix(0.5, 1.1, spread);
				iv = max(iv, (1.0 - smoothstep(hang * 0.5, hang, h_top)) * smoothstep(0.42 + thin, 0.56 + thin, vnoise(vec2(fp.x * 0.3, 21.0 + wall_k))));
				float runner = 0.0;
				if (kind == 0 && h_base < 11.0) {
					runner = ivy_runner(vec2(fp.x, h_base), wall_k, spread);
					iv = max(iv, runner);
				}
				iv *= 1.0 - glass_m * mix(0.88, 1.0, repair);
				if (iv > 0.02) {
					// Leaf by leaf up close (each its own green, darker at its edge); a soft mass far off.
					// A 9.5 cm leaf needs several pixels for its bright edge and
					// dark centre. Blend to the canopy before it sparkles.
					float lmix = 1.0 - smoothstep(0.014, 0.043, max(fwp.x, fwp.y));
					vec3 lf = vec3(0.38, 0.5, 0.0);
					if (lmix > 0.0) {
						lf = ivy_leaf(fp * 10.5);
					}
					// With individual leaves below pixel size, average the holes
					// between sprays instead of turning the vine into a solid cutout.
					float buds = smoothstep(0.18, 0.82, sprays);
					float mass = smoothstep(0.12, 0.94, iv) * mix(0.55, 0.88, spread);
					mass *= (0.52 + 0.48 * buds) * smoothstep(0.12, 0.52, body);
					// Keep the climbing stems legible when the distant canopy
					// fades. A broad wash of green can look like damp render.
					mass *= mix(1.0, 0.27 + 0.72 * runner, repair);
					float leaves = smoothstep(0.20, 0.62, iv) + (0.33 - lf.x) * 1.42;
					iv = mix(mass, smoothstep(0.29, 0.65, leaves), lmix);
					float dry = (0.65 + 0.35 * vnoise(fp * 0.25 + 40.0)) * (1.0 - spread);
					vec3 ivc = ivy_colour(lf, lmix, dry);
					vec3 tips = mix(vec3(0.23, 0.32, 0.116), vec3(0.34, 0.223, 0.109), dry);
					ivc = mix(ivc, tips, (1.0 - lmix) * buds);
					alb = mix(alb, ivc, iv);
					rough = mix(rough, 0.8, iv);
					metal *= 1.0 - iv;
					emi *= 1.0 - iv * 0.8;
					nm = mix(nm, vec3(0.5 + (lf.y - 0.5) * 0.22 * lmix, 0.5 + (fract(lf.y * 7.0) - 0.5) * 0.22 * lmix, 1.0), iv);
				}
			}
		}
	} else if (kind == 2) {
		// Roof membrane: tar or gravel ballast with seams, patches and ponding stains.
		vec2 p = wp.xz;
		// The ballast uses the existing concrete at the luma of the worn
		// slab (86 vs 133 in sRGB). Keep the whole block at eight samplers.
		vec3 a = (flags & 4) != 0 ? texture(tex_concrete, p * 0.12).rgb * (OUTPUT_IS_SRGB ? 0.646 : 0.416) : texture(tex_roof, p * 0.16).rgb;
		a = vec3(lum(a)) * 2.0;
		float big = vnoise(p * 0.22);
		float patch = step(0.72, vnoise(floor(p * 0.5) * 0.71 + 2.0));
		a *= mix(0.8, 1.08, big);
		a *= 1.0 - patch * 0.18 * (1.0 - repair);
		vec2 fw = fwidth(p);
		float fade = 1.0 - smoothstep(0.02, 0.08, max(fw.x, fw.y));
		float speck = (h21(floor(p * 22.0)) - 0.5) * 0.35 * fade;
		a *= 1.0 + speck;
		float seam_w = max(fw.x * 1.5, 0.015);
		float ln = band(fract(((flags & 8) != 0 ? p.x : p.y) * 0.9), 0.49, 0.51, seam_w);
		a *= 1.0 - ln * 0.22 * (1.0 - step(0.5, float(flags & 4)));
		float pv = vnoise(p * 0.3 + 11.0);
		float pond = smoothstep(0.55, 0.7, pv) * (1.0 - smoothstep(0.7, 0.85, pv));
		a *= 1.0 - pond * 0.4 * (1.0 - repair);
		alb = a * tint;
		// Moss and silt where water stood.
		alb = mix(alb, vec3(0.2, 0.21, 0.13), smoothstep(0.6, 0.85, pv) * 0.5 * dirty);
		rough = 0.95;
		spec = 0.3;
	} else if (kind == 3) {
		// Painted / galvanised metal: streaked, chalky paint, rust creeping from the top edge and the foot.
		float nz = vnoise(fp * 3.0 + wp.y);
		alb = tint * (0.8 + 0.3 * nz) * (0.85 + 0.3 * vnoise(vec2(fp.x * 9.0, fp.y * 0.6)));
		alb = mix(alb, tint * (1.03 + 0.1 * nz), repair);
		if ((flags & 16) != 0) {
			float hoop = band(fract(wp.y / 0.55), 0.45, 0.55, fwidth(wp.y / 0.55) + 0.01);
			alb *= 1.0 - hoop * 0.5;
		}
		if ((flags & 4096) != 0 && !top) {
			// Louvred plant screen.
			float sl = fract(fp.y / 0.22);
			alb *= mix(1.0, 0.45 + 0.75 * sl, 1.0 - far);
		}
		float rust = smoothstep(0.55, 0.85, vnoise(fp * 1.7 + 4.0)) * 0.6 * float((flags & 32) != 0);
		rust = max(rust, (1.0 - smoothstep(0.0, 0.25 + 0.5 * nz, min(h_base, h_top))) * 0.55);
		rust *= dirty;
		// Beside the camera the rust above is one flat brown on a pipe or a strap: flakes and pits there.
		float close = 1.0 - smoothstep(4.0, 11.0, length(vray));
		if (close > 0.0) {
			float flake = 0.62 * vnoise(fp * vec2(38.0, 21.0) + 7.0) + 0.38 * vnoise(fp * 95.0);
			alb *= 1.0 + (flake - 0.5) * 0.45 * close * (0.35 + 0.65 * dirty);
			float broken = smoothstep(0.34, 0.62, rust + (flake - 0.5) * 0.9) * smoothstep(0.0, 0.15, rust);
			rust = mix(rust, broken * 0.9, close);
			nz = mix(nz, flake, close);
		}
		alb = mix(alb, vec3(0.3, 0.16, 0.09) * (0.7 + 0.6 * nz), rust);
		rough = mix(0.5, 0.9, rust);
		metal = 0.45 * (1.0 - rust);
	} else if (kind == 4) {
		// Solar skin: dark blue cells in a silver frame, on roofs and as wall cladding; dust-dulled.
		vec2 c = (top ? wp.xz : fp) / 0.55;
		vec2 aa2 = fwidth(c);
		float cell = band(fract(c.x), 0.06, 0.94, aa2.x) * band(fract(c.y), 0.06, 0.94, aa2.y);
		float hc = h21(floor(c));
		alb = mix(vec3(0.4, 0.41, 0.42), vec3(0.03, 0.05, 0.11) * (0.8 + 0.5 * hc), cell);
		alb = mix(alb, vec3(0.02), step(0.93, hc) * cell * (1.0 - repair));  // dead cells
		float dust2 = vnoise(c * 0.35 + 3.0) * dirty;
		alb = mix(alb, vec3(0.33, 0.3, 0.26), dust2 * 0.45);
		rough = mix(mix(0.4, 0.1, cell), 0.7, dust2);
		metal = 0.5 * cell * (1.0 - dust2);
		spec = 0.7;
	} else if (kind == 5) {
		// Dry planter soil with leaf litter; [greening] dark and moist again once the block is clean.
		alb = tint * (0.7 + 0.5 * vnoise(wp.xz * 9.0)) * (0.85 + 0.3 * h21(floor(wp.xz * 30.0)));
		alb *= mix(1.0, 0.7, smoothstep(0.5, 0.95, life.g));
		rough = 1.0;
	} else if (kind == 6) {
		// Flat colour (plastic, wood, dead plants).
		alb = tint * (0.8 + 0.3 * vnoise(fp * 4.0));
		alb = mix(alb, vec3(lum(alb)) * vec3(1.0, 0.97, 0.9), 0.3 * dirty);
		alb *= 1.0 - 0.35 * smoothstep(0.5, 0.85, vnoise(fp * 1.6 + 8.0)) * dirty;
		rough = 0.85;
		if ((flags & 4096) != 0) {
			// Old house paint on boards and frames (BuildingDetail.F_PAINT): chalky along the grain,
			// rain runs down it, and it flakes off in thin slivers to the grey wood.
			vec2 q = fp + vec2(wp.x + wp.z, 0.0) * 0.13;
			alb = tint * (0.9 + 0.14 * vnoise(q * vec2(0.8, 5.0))) * (1.0 - 0.2 * dirty * smoothstep(0.45, 0.9, vnoise(vec2(q.x * 5.0, q.y * 0.35))));
			float worn = 0.62 * vnoise(q * vec2(2.2, 19.0)) + 0.38 * vnoise(q * 0.55 + 3.0);
			float flake = smoothstep(0.67, 0.74, worn) * dirty;
			alb = mix(alb, vec3(0.34, 0.31, 0.27) * (0.8 + 0.4 * vnoise(q * vec2(3.0, 40.0))), flake * mix(0.8, 0.45, far));
			alb = mix(alb, lum(alb) * vec3(0.98, 0.93, 0.84), 0.38 * dirty) * (1.0 - 0.2 * dirty);
			rough = 0.9;
		}
		if ((flags & 8192) != 0) {
			// [greening] A rooftop or terrace planting (BuildingDetail.F_PLANT): dry stalks and a
			// withered shrub while the block is dirty, back in leaf (olive, plant by plant) as it is
			// cleaned, and a few pale flowers once it is planted too (stage 3).
			float th = 0.55 + 0.3 * h21(floor(wp.xz * 1.3) + 7.0);  // each planting its own moment
			float wake = smoothstep(th, th + 0.15, life.g);
			vec3 leaf = vec3(0.11, 0.17, 0.05) * (0.8 + 0.45 * vnoise(wp.xz * 7.0 + wp.y * 5.0));
			alb = mix(alb, leaf, wake);
			float bloom = step(0.84, h21(floor(wp.xz * 11.0) + floor(wp.y * 11.0) * 3.1)) * smoothstep(0.85, 1.0, life.b) * wake;
			alb = mix(alb, vec3(0.66, 0.64, 0.56), bloom);
			rough = mix(rough, 0.75, wake);
		}
	} else if (kind == 7) {
		// Coping / cornice: cast stone, weathered grey with dark runs from its top.
		vec3 c = texture(tex_concrete, fp * 0.3).rgb;
		alb = vec3(lum(c)) * 1.25 * tint;
		nm = texture(nrm_concrete, fp * 0.3).rgb;
		if (!top) {
			float c2 = vnoise(vec2(fp.x * 5.0, 2.0));
			alb *= 1.0 - (0.2 + 0.4 * c2) * (1.0 - smoothstep(0.0, 0.5, h_top)) * dirty;
			alb *= 1.0 - 0.3 * (1.0 - smoothstep(0.0, 0.08, h_base));
		} else {
			alb *= 0.8 + 0.25 * vnoise(wp.xz * 1.3);
		}
		rough = 0.88;
	} else if (kind == 8) {
		alb = tint;
		rough = 0.8;
	} else if (kind == 10) {
		// Mast beacons follow the AWAKE block. The outskirts only receive mean clean share.
		float power = life_on > 0.5 ? smoothstep(0.46, 0.66, life.b) : max(smoothstep(0.7, 0.9, life.g), v_mend);
		alb = tint * (0.16 + 0.34 * power);
		emi = tint * (2.4 * life_night * power);
		rough = 0.3;
	} else if (kind == 11) {
		// Recessed behind the kit glass. Vary the blind drop by room, keeping its
		// silhouette against the light when that particular household wakes up.
		vec2 cell = fp / vec2(BAY, FLOOR_H);
		vec2 id = floor(cell);
		vec2 f = fract(cell);
		float shade = h21(id + v_salt + 3.5);
		float fitted = refit(repair, id.y, shade);
		float lift = fp.y < FLOOR_H ? max(fitted, shutter_lift(life)) : fitted;
		float jam = 0.94 - 0.7 * shade;
		float open_drop = fp.y < FLOOR_H ? 0.59 + 0.35 * shade : 0.86 - 0.31 * shade;
		float bottom = mix(jam, max(jam, open_drop), lift);
		float blind = smoothstep(bottom - 0.01 - fwp.y, bottom + 0.01 + fwp.y, f.y);
		float slats = (fract(fp.y * 9.0) - 0.5) * (1.0 - far);
		float room_tone = h21(id + 5.7);
		vec3 cloth = mix(vec3(0.23, 0.15, 0.1), vec3(0.21, 0.25, 0.26), room_tone);
		cloth *= 1.0 + 1.15 * fitted;
		// Daylight reaches warm plaster or cool paint under the lifted blind.
		vec3 inside = mix(vec3(0.37, 0.275, 0.19), vec3(0.17, 0.26, 0.29), smoothstep(0.12, 0.55, room_tone));
		inside *= (0.48 + f.y) * (1.0 - 0.27 * smoothstep(bottom - 0.15, bottom, f.y));
		vec3 backing = mix(vec3(0.043, 0.039, 0.035), inside, fitted);
		alb = mix(backing, cloth * (0.72 + 0.46 * slats), blind);
		float lit = step(1.0 - life.r, h21(id + 11.0 + v_salt));
		if (fp.y < FLOOR_H) {
			lit *= smoothstep(0.8, 1.0, life.b);
		}
		vec3 glow = mix(vec3(1.0, 0.66, 0.32), vec3(0.73, 0.84, 1.0), step(0.86, shade));
		emi = glow * lit * life_night * (1.0 - 0.84 * blind) * (0.55 + 0.5 * f.y);
		float pixel = max(fwp.x, fwp.y);
		float display = (1.0 - blind) * stock_detail(pixel);
		if (fp.y < FLOOR_H && display > 0.0) {
			vec2 slope = vec2(side_x ? vray.z : vray.x, vray.y) / max(-dot(vray, n), 0.22 * dist);
			vec3 stock = shop_interior(fp, slope, pixel * 0.63, lift);
			alb = mix(alb, stock, display);
			emi = mix(emi, stock * SHOP_LIGHT * lit * life_night, display);
		} else if (fitted > 0.0 && shade < 0.38 && display > 0.0) {
			// Inside the kit the sill varies with the insert. Set a narrow
			// wooden shelf just above the apartment glazing's 0.57 m foot.
			vec2 shelf = f * vec2(BAY, FLOOR_H) - vec2(0.0, 0.62);
			vec4 pot = sill_plant(shelf, BAY, shade / 0.38, pixel * 0.7);
			float board = band(shelf.y, -0.034, 0.045, fwp.y);
			float cover = max(pot.a, board) * fitted * display;
			alb = mix(alb, mix(pot.rgb, vec3(0.32, 0.2, 0.12), board), cover);
			emi *= 1.0 - 0.88 * cover;
		}
	} else if (kind == 12) {
		// Dock wood. Long streaks follow the board or rise from the waterline.
		// Resolve the finer fibres only while the timber is nearby.
		vec2 wood = top ? vec2(dot(wp.xz, vec2(UV.y, -UV.x)), dot(wp.xz, UV)) : fp;
		float grey = vnoise(wood * vec2(4.1, 0.72));
		float grain = 0.5;
		if (far < 1.0) {
			grain = mix(vnoise(wood * vec2(27.0, 2.1) + grey * 0.55), 0.5, far);
		}
		alb = mix(tint, vec3(lum(tint)), 0.1 + 0.33 * grey) * (0.54 + 0.42 * grey + 0.44 * grain);
		rough = 0.82 + 0.13 * grain;
		spec = 0.21;
	} else if (kind == 13) {
		// One UV across the canopy and its scalloped apron. Canvas bleaches
		// at the forward fold, with seams and water stains below each rib.
		vec2 px = max(fwidth(UV), vec2(0.002));
		float strip = mod(UV.x, 0.52);
		float edge = min(UV.x, 2.6 - UV.x);
		float stripe = ((flags & 64) != 0) ? band(strip, 0.13, 0.39, px.x) : band(edge, 0.10, 0.17, px.x);
		float seam = (1.0 - smoothstep(0.012 - px.x, 0.017 + px.x, abs(strip - 0.26)));
		float piping = band(UV.y, 0.19, 0.214, px.y) + band(UV.y, -0.014, 0.018, px.y);
		float close = 1.0 - smoothstep(0.018, 0.062, max(px.x, px.y));
		float billow = cos(strip * 12.083);
		float stain = vnoise(UV * vec2(4.0, 1.1) + wp.xz * 0.07);
		vec3 canvas = mix(tint * (0.69 + 0.32 * repair), vec3(0.67, 0.57, 0.43) * (1.0 + 0.28 * repair), stripe * 0.87);
		canvas *= 0.84 + 0.105 * billow - 0.30 * seam * close;
		canvas = mix(canvas, vec3(0.72, 0.61, 0.42), 0.77 * piping * close);
		canvas = mix(canvas, vec3(lum(canvas)) * vec3(1.0, 0.97, 0.9), 0.32 * dirty);
		float drips = vnoise(UV * vec2(16.0, 1.5)) * (0.42 + 0.58 * close);
		alb = canvas * (0.93 + 0.22 * stain - dirty * (0.36 * stain + 0.2 * drips));
		alb *= 1.0 - 0.3 * smoothstep(0.1, 0.25, UV.y);
		rough = 0.91;
		spec = 0.19;
	} else {
		// Skylight glass.
		alb = vec3(0.2, 0.25, 0.3) + tint * 0.05;
		rough = 0.12;
		metal = 0.7;
		emi = vec3(1.0, 0.66, 0.32) * life_night * v_mend * step(0.42, h21(floor(wp.xz * 0.6 + 0.3) + floor(wp.y / 3.0)));
		spec = 0.7;
	}
	// [v6life] A clean block gets its colour back (facades, awnings, roofs a little).
	alb = mix(alb, mix(vec3(lum(alb)), alb, 1.3) * 1.07, life.g * (kind == 2 ? 0.3 : 0.85));
	ALBEDO = clamp(alb, 0.0, 1.0);
	EMISSION = emi;
	NORMAL_MAP = nm;
	// [art3] The wall's relief fades out with distance: far off it only made the walls sparkle.
	NORMAL_MAP_DEPTH = 0.8 * (1.0 - smoothstep(60.0, 180.0, dist));
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
}
