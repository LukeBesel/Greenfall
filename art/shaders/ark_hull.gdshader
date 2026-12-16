shader_type spatial;
// [v11film] The ark Cradle's skin (story/cradle_ship.gd). The hull is a few big smooth shapes, so
// the shader gives it what tells the eye "this is a huge ship".
// [g9film] Reworked (owner: the film "was not up to par"; the ark read as a white plastic toy:
// flat bright white, an even pattern of tiny black window dots, orange stripes). Now:
//   - the paint is the Settler livery, warm white #d9d2c4 (COLOR.rgb is sRGB: it is linearised
//     here; it was used raw, which made every white a near-1.0 linear white), graphite where the
//     mesh says so;
//   - plates of uneven value: each plate a little lighter or darker, a few swapped for a cooler
//     grey, long soft streaks of wear running aft, a darker frame line every few metres;
//   - the underside is darker (heat-shield graphite fading in below the waterline);
//   - windows are deck strips: one thin graphite band per deck with small windows in it, lit in
//     runs (a lit compartment, a dark one), warm, and fewer. An unlit window is dark glass in the
//     graphite band, so it does not read as a black dot on white.
// UV is in metres (x round the shape, y along it). COLOR.a marks where windows may be.
// power 0..1: how many runs stay lit (the storm puts half the ship in the dark);
// alarm 0..1: lit windows pulse red. No screen-space tricks: the same on Forward+ and
// Compatibility.
uniform bool bridge_glass = false;
uniform vec2 plate = vec2(2.6, 1.3);
// Window spacing: x round the shape (grid mode), y along it.
uniform vec2 window_cell = vec2(0.9, 0.62);
uniform vec4 window_col : source_color = vec4(1.0, 0.78, 0.5, 1.0);
uniform float window_energy = 1.7;
uniform float power : hint_range(0.0, 1.0) = 1.0;
uniform float alarm : hint_range(0.0, 1.0) = 0.0;
uniform float roughness : hint_range(0.0, 1.0) = 0.5;
uniform float metallic : hint_range(0.0, 1.0) = 0.2;
uniform float seam_dark : hint_range(0.0, 1.0) = 0.2;
// Window decks by height on the shape (object space y): (centre, half height) twice. A half
// height of 0 = no deck there; with both 0 the windows go in a grid wherever COLOR.a says.
uniform vec4 decks = vec4(0.0);
// Share of the window runs that are lit, and a run's length in metres.
uniform float lit_share : hint_range(0.0, 1.0) = 0.42;
uniform float run_len = 3.4;
// How dark the belly goes (0 = no darker), and a frame line every `frame_step` metres along.
uniform float belly_dark : hint_range(0.0, 1.0) = 0.55;
// [space2] Grid mode only: 1 = each window row is a graphite deck band with wide slot windows in
// it (the ring); 0 = small square windows on the paint.
uniform float strip : hint_range(0.0, 1.0) = 0.0;
uniform float frame_step = 5.5;
varying vec3 lp;
varying vec3 ln;

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

void fragment() {
	vec3 paint = pow(COLOR.rgb, vec3(2.2));
	float gate = COLOR.a;
	// Plates: every other row is shifted half a plate, like bricks.
	vec2 pu = UV / plate;
	float row = floor(pu.y);
	pu.x += 0.5 * mod(row, 2.0);
	vec2 cell = floor(pu);
	vec2 f = fract(pu);
	vec2 w = fwidth(pu) * 1.2 + vec2(0.01, 0.018);
	float seam = 1.0 - min(smoothstep(0.0, w.x, f.x) * smoothstep(0.0, w.x, 1.0 - f.x),
			smoothstep(0.0, w.y, f.y) * smoothstep(0.0, w.y, 1.0 - f.y));
	// Far away the seams melt into the paint instead of shimmering.
	float far = smoothstep(0.25, 0.9, max(fwidth(pu.x), fwidth(pu.y)));
	seam *= 1.0 - far;
	float h = hash2(cell);
	float tone = 0.88 + 0.16 * h;
	vec3 col = paint * tone;
	// A few plates were replaced at some time: a cooler, slightly darker grey.
	float swap = step(0.93, hash2(cell + 17.0));
	col = mix(col, paint * vec3(0.78, 0.8, 0.82), swap * 0.8);
	// Wear: long soft streaks running aft, and broad patches of lighter and darker paint.
	float streak = vnoise(vec2(UV.x * 1.3, UV.y * 0.07));
	float patch = vnoise(UV * vec2(0.16, 0.11) + 4.0);
	col *= mix(0.86, 1.04, streak) * mix(0.9, 1.05, patch);
	col *= 1.0 - seam * seam_dark;
	// A structural frame line every few metres along the ship.
	float fr = abs(fract(UV.y / frame_step) - 0.5) * frame_step;
	float fw = fwidth(UV.y) * 1.5 + 0.03;
	col *= 1.0 - 0.38 * (1.0 - smoothstep(fw, fw * 2.0, abs(fr - 0.5 * frame_step))) * (1.0 - far);
	// The belly: heat-shield graphite fades in below the waterline.
	float belly = 1.0 - smoothstep(-0.7, 0.05, normalize(ln).y);
	col = mix(col, col * vec3(0.34, 0.35, 0.37), belly * belly_dark);
	// Flush service covers with a narrow lip and recessed cooling slats.
	// Resolve the slats into the panel colour before they become subpixel.
	vec2 local = abs(f - vec2(0.5, 0.48));
	vec2 box = local - vec2(0.32, 0.25);
	float edge = length(max(box, vec2(0.0))) + min(max(box.x, box.y), 0.0) - 0.045;
	float aa = max(max(w.x, w.y), 0.01);
	float cover = (1.0 - smoothstep(-aa, aa, edge)) * step(0.71, h) * (1.0 - far);
	float slats = 0.5 + 0.5 * cos(f.y * 52.36) * (1.0 - smoothstep(0.035, 0.095, w.y));
	float vent = step(0.91, h) * (1.0 - smoothstep(0.18, 0.24, local.x));
	col *= 1.0 - cover * (0.19 + 0.49 * vent * slats);
	col *= 1.0 - 0.46 * cover * (1.0 - smoothstep(0.0, aa * 1.7, abs(edge)));
	float win = 0.0;
	float lit = 0.0;
	float wid = 0.0;
	if (decks.y + decks.w > 0.0) {
		// Deck strips: which deck (0 / 1), where across its band (-1..1).
		float d0 = abs(lp.y - decks.x) / max(decks.y, 0.001);
		float d1 = abs(lp.y - decks.z) / max(decks.w, 0.001);
		float deck = d0 < d1 ? 0.0 : 1.0;
		float dv = min(d0, d1);
		float band = (1.0 - smoothstep(0.92, 1.0, dv)) * gate;
		col = mix(col, vec3(0.05, 0.052, 0.056), band * 0.75);
		float along = UV.y / window_cell.y;
		float wi = floor(along);
		float wf = abs(fract(along) - 0.5);
		float aw = fwidth(along) * 0.9;
		float sh = (1.0 - smoothstep(0.2 - aw, 0.2 + aw, wf)) * (1.0 - smoothstep(0.45, 0.62, dv));
		win = sh * band;
		float side = sign(lp.x) + 2.0;
		float run = floor((UV.y + 7.0 * hash2(vec2(deck, side))) / run_len);
		vec2 rid = vec2(run, deck * 3.0 + side);
		lit = step(1.0 - lit_share, hash2(rid + 5.0)) * step(0.12, hash2(vec2(wi, side + deck * 7.0)));
		// The runs that stay on when the power drops are always the same ones.
		lit *= step(hash2(rid + 31.0), power * 1.02);
		wid = hash2(rid + 13.0);
	} else {
		// Grid windows (the ring): small, in runs along x.
		vec2 wu = UV / window_cell;
		vec2 wc = floor(wu);
		vec2 wf = fract(wu);
		vec2 d = abs(wf - 0.5);
		vec2 aw = fwidth(wu) * 0.9;
		vec2 half_win = mix(vec2(0.22, 0.16), vec2(0.36, 0.2), strip);
		float sh = (1.0 - smoothstep(half_win.x - aw.x, half_win.x + aw.x, d.x)) * (1.0 - smoothstep(half_win.y - aw.y, half_win.y + aw.y, d.y));
		float frame = (1.0 - smoothstep(0.34, 0.4, d.x)) * gate * (1.0 - strip);
		col = mix(col, vec3(0.03, 0.032, 0.036), frame * 0.5);
		// The deck band: graphite across the row, a thin warm-white sill above and below.
		float bandv = (1.0 - smoothstep(0.34 - aw.y, 0.34 + aw.y, d.y)) * gate * strip;
		col = mix(col, vec3(0.05, 0.052, 0.056), bandv * 0.8);
		win = sh * gate;
		vec2 rid = vec2(floor(UV.x / run_len + 3.0 * hash2(vec2(wc.y, 1.0))), wc.y);
		lit = step(1.0 - lit_share, hash2(rid + 5.0)) * step(0.15, hash2(wc + 7.0));
		lit *= step(hash2(rid + 31.0), power * 1.02);
		wid = hash2(rid + 13.0);
	}
	col = mix(col, vec3(0.02, 0.022, 0.026), win);
	float pulse = 0.55 + 0.45 * sin(TIME * 4.0 + wid * 3.0);
	vec3 wcol = mix(window_col.rgb * mix(vec3(1.0), vec3(1.0, 0.9, 0.8), wid), vec3(1.0, 0.16, 0.1), alarm * pulse);
	// Weathering along plate edges and tiny unpainted fasteners. Mask
	// with derivatives to keep the surface quiet on the distant ark.
	float orange = step(0.55, paint.r - paint.b);
	float grain = vnoise(UV * vec2(37.0, 12.0));
	float detail = 1.0 - smoothstep(0.065, 0.22, aa);
	float bolt = 1.0 - smoothstep(0.018, 0.018 + aa, length((local - vec2(0.41, 0.39)) * vec2(1.0, 1.6)));
	float scuff = smoothstep(0.45, 0.86, grain) * seam;
	col = mix(col, vec3(0.36, 0.38, 0.4), scuff * detail);
	col *= 1.0 - detail * (0.52 * bolt + 0.13 * grain);
	// Swept paired stripes on the orange bodywork. UV2 follows each
	// changing section so the pinstripes converge towards the bow.
	float enamel = UV2.y;
	float across = abs(UV2.x - 0.5);
	float bevel = clamp(fwidth(across), 0.001, 0.05);
	float stripe = 1.0 - smoothstep(0.055 - bevel, 0.055 + bevel, abs(across - 0.265));
	float pin = 1.0 - smoothstep(0.007 - bevel, 0.007 + bevel, abs(across - 0.341));
	float rim_trim = smoothstep(0.402 - bevel, 0.402 + bevel, across);
	float carbon = max(stripe, rim_trim) * enamel;
	// Staggered hexagonal recesses in the black air intakes. Fade
	// to brushed graphite at distances where the holes would alias.
	vec2 grid = UV * 5.0;
	vec2 step_size = vec2(1.0, 1.73205);
	vec2 a = abs(mod(grid, step_size) - step_size * 0.5);
	vec2 b = abs(mod(grid + step_size * 0.5, step_size) - step_size * 0.5);
	vec2 hex = dot(a, a) < dot(b, b) ? a : b;
	float dist = max(hex.x, dot(hex, vec2(0.5, 0.866025)));
	float perforation = smoothstep(0.34, 0.47, dist) * (1.0 - smoothstep(0.18, 0.9, length(fwidth(grid))));
	col = mix(col, vec3(0.028, 0.037, 0.049) * (0.8 + perforation * 1.8) * tone, carbon);
	float lacquer = max(orange, enamel) * (1.0 - carbon);
	float fresnel = pow(1.0 - clamp(dot(VIEW, NORMAL), 0.0, 1.0), 4.0);
	ALBEDO = col;
	ROUGHNESS = mix(roughness + 0.12 * hash2(cell + 3.0) + 0.1 * belly, 0.1, win) - 0.1 * lacquer;
	METALLIC = metallic + 0.24 * carbon;
	SPECULAR = 0.45;
	CLEARCOAT = 0.72 * lacquer;
	CLEARCOAT_ROUGHNESS = 0.18;
	EMISSION = wcol * win * lit * window_energy * (0.7 + 0.5 * wid) * (1.0 - far * 0.35);
	EMISSION += vec3(1.0, 0.19, 0.008) * power * (0.105 * lacquer + 0.94 * pin * enamel);
	EMISSION += vec3(0.28, 0.41, 0.56) * fresnel * 0.27;
	if (bridge_glass) {
		// A horizon reflected in smoked glass, fixed in world space as
		// the camera passes. Keep the sun specular from the real light.
		vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
		float rim = pow(1.0 - clamp(dot(VIEW, NORMAL), 0.0, 1.0), 3.0);
		float horizon = exp(-abs(ray.y + 0.18) * 15.0);
		float sky = smoothstep(0.21, 0.58, -ray.y);
		ALBEDO = vec3(0.018, 0.043, 0.064);
		ROUGHNESS = 0.17;
		METALLIC = 0.48;
		EMISSION = vec3(0.13, 0.51, 0.88) * (rim * 0.68 + horizon * 0.64 + sky * 0.21);
	}
}
