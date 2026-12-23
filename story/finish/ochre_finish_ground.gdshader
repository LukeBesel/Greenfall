shader_type spatial;
// [ochre-finish] The film's pit (story/finish/ochre_finish_set.gd): quarried rock in beds, with
// joints, drill marks, stains and broken stone at each wall's foot; gravel benches with old wheel
// tracks; and what the water does to it: damp earth, pools on every bench, and grass that spreads from the
// stream. Vertex COLOR: r = bench level, g = flat (1) or wall (0), b = across (0 crest .. 1 toe on a
// bench, 0 foot .. 1 top on a wall), a = inside the pit. UV = (metres along the bench, pit radius).
// UV2 = (metres from the stream along the bench, metres down the stream at this radius).
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://story/finish/ochre_finish_lib.gdshaderinc"

uniform sampler2D tex_rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_rock : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_gravel : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_gravel : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_sand : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_crack : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float front = 0.0;        // metres the water has come down the stream
uniform float green_front = 0.0;  // metres the green has followed it
uniform float pools = 0.0;        // metres along the benches the pools have filled, from the stream
uniform float dry = 1.0;          // 1 the dust-blown pit as it was found, 0 cleaned
uniform float bench_in = 225.0;
uniform float bench_step = 17.0;
uniform float wall_w = 5.5;
uniform vec3 c_ochre = vec3(0.5, 0.31, 0.165);
uniform vec3 c_terra = vec3(0.4, 0.2, 0.125);
uniform vec3 c_cream = vec3(0.68, 0.52, 0.35);
uniform vec3 c_plum = vec3(0.25, 0.135, 0.12);
uniform vec3 c_dust = vec3(0.6, 0.42, 0.26);
uniform vec3 grass_a = vec3(0.36, 0.66, 0.24);
uniform vec3 grass_b = vec3(0.66, 0.78, 0.33);

varying vec3 wpos;
varying vec3 wnrm;

vec3 two(sampler2D t, vec2 p, float s) {
	return mix(texture(t, p * s).rgb, texture(t, p * s * 0.27 + vec2(0.37, 0.71)).rgb, 0.42);
}

vec3 bed_colour(float id) {
	float h = h21(vec2(id, 3.7));
	vec3 c = mix(c_ochre, c_terra, smoothstep(0.3, 0.5, h));
	c = mix(c, c_cream, smoothstep(0.62, 0.7, h));
	c = mix(c, c_plum, smoothstep(0.84, 0.88, h));
	return c * (0.86 + 0.28 * h21(vec2(id, 9.1)));
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p = wpos.xz;
	vec3 n = normalize(wnrm);
	float slope = 1.0 - clamp(n.y, 0.0, 1.0);
	float flat_b = COLOR.g;
	float across = COLOR.b;
	float pit = COLOR.a;
	float lvl = COLOR.r;
	float dist = length(CAMERA_POSITION_WORLD - wpos);
	float near = 1.0 - smoothstep(60.0, 420.0, dist);
	float n1 = fbm(p * 0.012);
	float n2 = fbm(p * 0.075 + 11.0);
	float n3 = vn(p * 0.6 + 5.0);
	float n4 = vn(p * 2.3 + 9.0);
	float bench = floor((UV.y - bench_in) / bench_step);
	float up_bench = step(0.0, bench) * step(bench, 8.5) * pit;
	float arc = UV.x / max(UV.y, 1.0) * mix(UV.y, bench_in + bench_step * bench + 11.0, up_bench);

	// --- Rock ------------------------------------------------------------------------------
	float wallness = smoothstep(0.3, 0.5, slope + (n3 - 0.5) * 0.12);
	float y = wpos.y + (vn(vec2(arc * 0.012, 2.0)) - 0.5) * 3.2 + (vn(vec2(arc * 0.09, wpos.y * 0.2)) - 0.5) * 0.7;
	float b = y / 1.9 + vn(vec2(y * 0.23, 1.0)) * 1.5;
	float id = floor(b);
	float f = fract(b);
	vec3 c = mix(bed_colour(id), bed_colour(id + 1.0), smoothstep(0.93, 1.0, f));
	float lam = vn(vec2(arc * 0.06, y * 5.2)) * 0.6 + vn(vec2(arc * 0.15, y * 13.0)) * 0.4 * near + 0.2 * (1.0 - near);
	c *= 0.76 + 0.46 * lam;
	// Under each bed's lip a shadow, on it a pale worn edge; upright joints break the beds into blocks.
	float lip = smoothstep(0.86, 0.97, f);
	float under = 1.0 - smoothstep(0.0, 0.16, f);
	float jx = arc / (2.4 + 3.2 * h21(vec2(id, 5.0))) + h21(vec2(id, 8.0)) * 9.0 + (vn(vec2(arc * 0.6, y * 0.9)) - 0.5) * 0.35;
	float jd = abs(fract(jx) - 0.5) * 2.0;
	float joint = smoothstep(0.95, 1.0, jd) * vn(vec2(arc * 0.3, y * 1.4)) * step(0.76, h21(vec2(floor(jx + 0.5), id)));
	float block = h21(vec2(floor(jx), id + 0.3));
	float worn = 0.35 + 0.65 * smoothstep(0.3, 0.65, vn(vec2(arc * 0.11, id * 3.3)));  // in places the beds have weathered into one face
	c *= (1.0 - 0.28 * under * worn) * (1.0 + 0.16 * lip) * (1.0 - 0.3 * joint) * (0.9 + 0.2 * block);
	// Where the walls were blasted, the drill holes still show as fine upright grooves.
	float drill_at = smoothstep(0.55, 0.66, vn(vec2(arc * 0.03, bench * 3.0 + 1.0)));
	float dr = abs(fract(arc / 1.25) - 0.5) * 2.0;
	float drill = smoothstep(0.78, 0.96, dr) * drill_at * smoothstep(0.1, 0.3, across);
	c *= 1.0 - 0.17 * drill * near;
	// Rain and rust have run down from every crest.
	float run = fbm(vec2(arc * 0.42, y * 0.035 + bench));
	c = mix(c, c * vec3(0.46, 0.38, 0.38), smoothstep(0.52, 0.72, run) * 0.62 * smoothstep(0.0, 0.6, across));
	c = mix(c, c_cream * 0.9, smoothstep(0.7, 0.85, fbm(vec2(arc * 0.3 + 40.0, y * 0.03))) * 0.28);
	vec3 tw = pow(abs(n), vec3(4.0));
	tw /= (tw.x + tw.y + tw.z);
	vec3 rk = two(tex_rock, wpos.zy, 0.11) * tw.x + two(tex_rock, wpos.xy, 0.11) * tw.z + two(tex_rock, p, 0.11) * tw.y;
	float rl = dot(rk, vec3(0.333));
	c *= 0.28 + rl * 1.75;
	float grit = vn(vec2(arc * 1.9, y * 2.6)) * 0.55 + vn(vec2(arc * 5.3, y * 6.1)) * 0.45;
	c *= mix(1.0, 0.7 + 0.6 * grit, near);

	// --- Level ground ----------------------------------------------------------------------
	vec3 grav = two(tex_gravel, p, 0.19);
	float gl = dot(grav, vec3(0.333));
	vec3 soil = mix(c_terra, c_ochre, 0.35 + 0.5 * n2) * (0.42 + gl * 1.5);
	soil = mix(soil, grav * vec3(1.0, 0.82, 0.68), 0.5);
	float stones = smoothstep(0.66, 0.8, vn(p * 2.9 + 31.0)) * smoothstep(0.45, 0.7, n2 * 0.6 + n3 * 0.4);
	soil = mix(soil, c_cream * (0.35 + 0.6 * n4) * (0.5 + gl), stones * 0.55 * near);
	soil *= 0.78 + 0.44 * vn(p * 1.1 + 3.0);
	vec3 sand = two(tex_sand, p, 0.12) * vec3(0.98, 0.72, 0.48);
	soil = mix(soil, sand, (1.0 - pit) * (0.72 + 0.2 * n1) + pit * smoothstep(0.55, 0.75, n2) * 0.45);
	// Broken stone: scree at every wall's foot, running a little up the wall and out on the bench.
	float foot = flat_b > 0.5 ? smoothstep(0.76, 0.97, across + (n3 - 0.5) * 0.2) : 1.0 - smoothstep(0.02, 0.3, across + (n3 - 0.5) * 0.24);
	foot *= pit * step(0.02, lvl + (1.0 - flat_b));
	float peb = vn(p * 3.6 + wpos.y * 2.0);
	float peb2 = vn(p * 8.0 - wpos.y * 3.0);
	vec3 scree = mix(c_ochre, c_cream, peb2 * 0.6) * (0.38 + 0.75 * peb) * (0.55 + gl);
	// Two old wheel tracks round every bench, a wide worn road on the big one.
	float tr = up_bench * max(1.0 - smoothstep(0.02, 0.05, abs(across - 0.38 + (n1 - 0.5) * 0.1)), 1.0 - smoothstep(0.02, 0.05, abs(across - 0.62 + (n1 - 0.5) * 0.1)));
	soil *= 1.0 - 0.28 * tr * (0.6 + 0.4 * n3);
	// The pit's floor: a dried lake bed.
	float floor_ = pit * (1.0 - step(0.02, lvl)) * flat_b;
	vec3 mud = two(tex_crack, p, 0.16);
	soil = mix(soil, mix(vec3(0.62, 0.5, 0.37), c_dust, 0.4) * (0.45 + 1.1 * dot(mud, vec3(0.333))), floor_ * 0.9);
	float big = pit * flat_b * step(57.0, UV.y) * step(UV.y, bench_in);
	soil = mix(soil, c_dust * (0.4 + 1.2 * dot(mud, vec3(0.333))), big * smoothstep(0.42, 0.62, n1 + (n2 - 0.5) * 0.4) * 0.65);
	soil = mix(soil, scree, foot * (flat_b > 0.5 ? 0.85 : 1.0));

	vec3 alb = mix(soil, mix(c, scree, foot * (1.0 - flat_b) * 0.8), wallness);
	float rough = 0.92;
	// Sand lies on every ledge while nobody lives here.
	alb = mix(alb, c_dust * (0.75 + 0.4 * gl), dry * (0.2 + 0.4 * smoothstep(0.35, 0.7, n2)) * mix(0.75, 0.22, wallness));

	// --- What the water does ---------------------------------------------------------------
	float d = UV2.x;
	float s = UV2.y;
	float come = smoothstep(0.0, 5.0, front - s);
	float drip = vn(vec2(arc * 1.7, y * 0.16));
	float wet_w = mix(2.2 + n3 * 1.6, 2.6 + drip * 3.4, wallness);
	float wet = (1.0 - smoothstep(wet_w * 0.5, wet_w, d)) * come;
	// The pools: filled ones darken their banks and feed a green edge.
	float pin = up_bench * flat_b > 0.5 ? pool_in(arc, across, bench) : -5.0;
	float filled = smoothstep(-2.0, 2.0, pool_fill(pools, d, arc, across, bench));
	pin = abs(wpos.y - 11.0 * (bench + 1.0)) < 0.9 ? pin : -5.0;
	wet = max(wet, smoothstep(-1.1, 0.1, pin) * filled);
	float basin = smoothstep(-0.3, 0.9, pin);
	alb *= 1.0 - 0.16 * basin * (1.0 - filled);
	// Seepage down the walls under full pools.
	float seep = wallness * step(0.0, bench) * smoothstep(0.62, 0.8, vn(vec2(arc * 0.35, bench * 5.0 + 2.0))) * smoothstep(-6.0, 30.0, pools - d - bench * 2.5 - 20.0);
	wet = max(wet, seep * 0.8);
	alb = mix(alb, alb * vec3(0.4, 0.36, 0.36), wet);
	rough = mix(rough, 0.72, wet);

	// Grass: from the stream outward, along the pools, last over the open ground.
	float reach_out = mix(1.0 - smoothstep(14.0, 60.0, d + n2 * 20.0), 1.0, pit);
	float far_d = up_bench > 0.5 ? min(d * 0.8, max(0.0, d - pools) + 14.0 + bench * 3.0) : d * 1.15;
	float grown = smoothstep(0.0, 46.0, green_front - s - far_d + (n2 - 0.5) * 34.0) * reach_out;
	float patchy = mix(smoothstep(0.24, 0.5, n2 * 0.7 + n3 * 0.3 + grown * 0.14), 1.0, smoothstep(9.0, 3.0, d));
	float g = grown * patchy;
	g *= 1.0 - smoothstep(-0.25, 0.35, pin);              // not under the pools
	g *= mix(smoothstep(0.9, 1.7, d + n4 * 0.5), 1.0, 0.0); // nor in the stream
	g *= 1.0 - floor_ * (1.0 - smoothstep(30.0, 32.5, UV.y + n3 * 1.6));
	g *= 1.0 - 0.75 * tr * (1.0 - basin);
	float vine = smoothstep(0.5, 0.64, fbm(vec2(arc * 0.3, y * 0.1 + bench * 4.0))) * smoothstep(0.45, 0.95, across + (drip - 0.5) * 0.9);
	float moss = (1.0 - smoothstep(2.0, 7.5, d + n3 * 3.0)) * 0.8;
	g = mix(g, grown * clamp(vine * 0.62 + moss * smoothstep(0.35, 0.6, drip) + seep * 0.5, 0.0, 1.0), wallness);
	vec3 gt = wallness > 0.5 ? two(tex_grass, vec2(arc, y), 0.22) : two(tex_grass, p, 0.24);
	float field = up_bench * h21(vec2(floor(arc / 31.0 + bench * 0.37 + 0.5), bench + 2.0));
	vec3 leaf = gt * mix(grass_a, grass_b, clamp(n1 * 0.7 + field * 0.4 - 0.1, 0.0, 1.0)) * (0.7 + 0.6 * n4 * near + 0.3 * (1.0 - near));
	leaf *= mix(1.0, 0.62, wallness) * (0.8 + 0.4 * n3);
	// The desert blooms: drifts of flowers over the wide bench, told apart only close by.
	float drift = smoothstep(0.5, 0.72, fbm(p * 0.05 + 70.0)) * big * smoothstep(0.5, 1.0, grown);
	float dots = mix(0.28, smoothstep(0.62, 0.78, vn(p * 3.1 + 60.0)), 1.0 - smoothstep(30.0, 140.0, dist));
	leaf = mix(leaf, mix(vec3(0.85, 0.33, 0.1), vec3(0.86, 0.42, 0.44), smoothstep(0.4, 0.6, vn(p * 0.017 + 9.0))) * (0.6 + 0.6 * n4), drift * dots);
	alb = mix(alb, leaf, clamp(g, 0.0, 1.0) * 0.95);
	rough = mix(rough, 0.92, g);

	// Shade in the corner under each wall.
	alb *= pit > 0.5 ? (flat_b > 0.5 ? mix(1.0, 0.72, smoothstep(0.84, 1.0, across)) : mix(0.66, 1.0, smoothstep(0.0, 0.5, across))) : 1.0;
	alb *= mix(0.84, 1.1, n1);

	// --- Relief ----------------------------------------------------------------------------
	vec3 tn = mix(texture(nrm_gravel, p * 0.19).rgb, texture(nrm_rock, (tw.x > tw.z ? wpos.zy : wpos.xy) * 0.11).rgb, wallness) * 2.0 - 1.0;
	vec3 t1 = normalize(cross(n, vec3(0.0, 0.0, 1.0)) + vec3(0.0001));
	vec3 b1 = normalize(cross(t1, n));
	float nk = 0.8 * (1.0 - smoothstep(40.0, 260.0, dist)) * (1.0 - g * 0.6);
	vec3 wn = n + (t1 * tn.x + b1 * tn.y) * nk;
	// The beds' lips lean out over the hollows under them; joints and drill holes are cut in.
	float ledge = (smoothstep(0.7, 1.0, f) - 1.3 * (1.0 - smoothstep(0.0, 0.2, f))) * wallness * (1.0 - foot);
	wn.y += ledge * 0.55 * mix(0.45, 1.0, near);
	vec3 along = normalize(cross(vec3(0.0, 1.0, 0.0), n) + vec3(0.0001));
	float cut = (smoothstep(0.86, 0.99, jd) * sign(fract(jx) - 0.5) * 0.18 + smoothstep(0.7, 1.0, dr) * sign(fract(arc / 1.25) - 0.5) * drill_at * 0.16 + (block - 0.5) * 0.4) * wallness * (1.0 - foot) * near;
	wn += along * cut;
	wn += (vec3(peb - 0.5, 0.0, peb2 - 0.5)) * 0.9 * foot * near;
	ALBEDO = clamp(alb, vec3(0.0), vec3(1.0));
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(wn), 0.0)).xyz);
	ROUGHNESS = rough;
	SPECULAR = mix(0.2, 0.4, wet);
}
