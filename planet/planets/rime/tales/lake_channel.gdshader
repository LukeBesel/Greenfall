shader_type spatial;
// The channel that opens at the chapter's end (lake_props.gd channel(), set_channel()): dark moving
// water between broken edges. UV = (metres along, metres across), TANGENT runs along, so the edges'
// walls are seen as deep as the eye stands. open 0 = a hairline, 1 = full width; upto = metres opened.
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://planet/planets/rime/tales/lake_noise.gdshaderinc"

uniform float len = 20.0;
uniform float width = 3.0;
uniform float open = 0.0;
uniform float upto = 1e6;
uniform float seed = 0.0;
uniform vec3 light : source_color = vec3(0.16, 0.62, 0.8);

const float THICK = 0.34;  // from the ice's top down to the water

varying vec3 lpos;
varying vec3 leye;
varying vec3 lalong;

void vertex() {
	lpos = VERTEX;
	lalong = TANGENT;
	leye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	POSITION = lifted(PROJECTION_MATRIX, (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

float opened(float s) {
	float o = open * (1.0 - smoothstep(upto - 3.5, upto, s));
	return o * smoothstep(0.0, 3.0, s) * smoothstep(0.0, 3.0, len - s);
}

// Half the open width on one side (sd -1 or 1), in broken steps.
float half_w(float s, float sd, float o) {
	float q = s + sd * 37.0 + seed;
	float jag = 0.74 + 0.4 * facet(q * 0.55) + 0.2 * (facet(q * 1.7 + 4.0) - 0.5) + 0.08 * (facet(q * 6.1) - 0.5);
	return 0.5 * width * o * jag;
}

void fragment() {
	float s = UV.x;
	float y = UV.y - (facet(s * 0.45 + seed) - 0.5) * 0.34 * (1.0 - 0.4 * open) - (facet(s * 2.1 + seed) - 0.5) * 0.1;
	float px = max(length(fwidth(lpos.xz)) * 0.7, 0.003);
	float o = opened(s);
	float sd = y < 0.0 ? -1.0 : 1.0;
	float hw = half_w(s, sd, o);
	float d = abs(y);
	float reach = (1.0 - smoothstep(upto - 0.5, upto, s)) * smoothstep(0.0, 1.5, s) * smoothstep(0.0, 1.5, len - s);
	float lip = smoothstep(0.03, 0.4, o);

	// The eye's way down through the opening: to the far wall, or to the water.
	vec3 v = normalize(lpos - leye);
	vec3 along = normalize(lalong);
	vec3 across = vec3(-along.z, 0.0, along.x);
	float down = max(-v.y, 0.12);
	float ex = dot(v, across) / down;
	float es = dot(v, along) / down;
	float thick = THICK * smoothstep(0.02, 0.3, o);
	float hole = (1.0 - smoothstep(hw - px, hw + px, d)) * step(0.012, hw);
	float wall_sd = ex < 0.0 ? -1.0 : 1.0;
	float hw_far = half_w(s + es * thick * 0.5, wall_sd, o);
	float z = clamp((hw_far - wall_sd * y) / max(abs(ex), 0.001), 0.0, 9.0);  // where it meets the wall
	float wall = 1.0 - smoothstep(thick - 0.02, thick + 0.02, z);

	// Water.
	vec2 q = vec2(s + es * thick, y + ex * thick);
	float run = TIME * 0.22;
	vec2 slope = vec2(0.0);
	slope += (vec2(vnoise(q * vec2(1.3, 2.6) - vec2(run, 0.0)), vnoise(q * vec2(1.3, 2.6) + vec2(9.0 - run, 4.0))) - 0.5) * 0.17;
	slope += (vec2(vnoise(q * vec2(3.4, 6.2) - vec2(run * 3.1, run * 0.4)), vnoise(q * vec2(3.4, 6.2) + vec2(17.0 - run * 2.7, run))) - 0.5) * 0.12;
	float nearest = hw_far - abs(q.y);
	float swirl = vnoise(vec2(q.x * 0.7 - run * 1.2, q.y * 1.6 + slope.x * 2.0));
	vec3 water = mix(vec3(0.005, 0.02, 0.032), vec3(0.02, 0.08, 0.11), swirl);
	float under = exp(-max(nearest, 0.0) / 0.3);  // the ice's own blue shines into the water beside it
	// The night sky lies on it, drawn out into moving streaks by the ripples.
	float lean = pow(1.0 - clamp(dot(-v, normalize(vec3(slope.x * 3.0, 1.0, slope.y * 3.0))), 0.0, 1.0), 2.0);
	vec3 emit = light * (0.05 * under + 0.02 * smoothstep(0.5, 0.95, swirl)) + vec3(0.05, 0.13, 0.2) * lean;
	// Floes going slowly with it.
	vec2 fq = vec2(q.x - TIME * 0.055, q.y) * 1.05 + vec2(seed, 0.4);
	vec4 fl = cells(fq);
	float mid_y = abs(q.y - fl.w / 1.05);
	float is_floe = step(0.45, fl.y) * step(mid_y, hw_far - 0.3) * step(0.3, hw_far);
	// A floe: a broken plate with a few straight sides, turning very slowly.
	float fr = mix(0.17, 0.42, fract(fl.y * 17.0));
	float sides = floor(mix(4.0, 6.99, fract(fl.y * 41.0)));
	float seg = TAU / sides;
	vec2 fv = vec2(fl.z * mix(0.75, 1.1, fract(fl.y * 23.0)), fl.w + fl.z * 0.25 * (fract(fl.y * 61.0) - 0.5));
	float turn = mod(atan(fv.y, fv.x) + TIME * 0.03 * (fract(fl.y * 83.0) - 0.5) + fl.y * 60.0, seg) - seg * 0.5;
	float fd = min(fl.x * 0.5, fr * cos(seg * 0.5) / cos(turn) - length(fv) + (vnoise(fl.zw * 6.0 + fl.y * 30.0) - 0.5) * 0.08);
	float floe = smoothstep(0.03, 0.03 + px * 1.2, fd) * is_floe;
	float floe_rim = 1.0 - smoothstep(0.03, 0.09, fd);
	vec3 floe_c = mix(vec3(0.3, 0.44, 0.54), vec3(0.66, 0.75, 0.83), smoothstep(0.3, 0.75, fbm(fq * 4.0 + fl.y * 9.0)));
	floe_c = mix(floe_c, vec3(0.78, 0.86, 0.92), floe_rim * 0.6 * (0.5 + 0.5 * vnoise(fq * 14.0)));
	float brash = smoothstep(0.66, 0.78, vnoise(vec2(q.x - TIME * 0.02, q.y) * 9.0) + under * 0.5 - 0.27) * step(0.1, hw_far);

	// The wall: clear blue ice, white and crushed at the top, wet and dark at the water.
	float t = clamp(z / max(thick, 0.01), 0.0, 1.0);
	float sc = s + es * z;
	vec3 wall_c = mix(vec3(0.5, 0.68, 0.78), vec3(0.035, 0.2, 0.3), smoothstep(0.0, 0.75, t + (facet(sc * 5.0 + wall_sd * 9.0) - 0.5) * 0.4));
	float plane = h11(floor(sc * 2.6 + facet(sc * 7.0 + z * 9.0) * 0.7) + wall_sd * 50.0);  // broken in upright faces
	wall_c *= 0.55 + 0.75 * plane;

	// The top beside it: crushed white lip, thin cracks along it, a thaw-dark rim.
	float out_m = d - hw;
	float ragged = vnoise(lpos.xz * 2.2);
	float lip_w = (0.14 + 0.55 * ragged) * mix(0.25, 1.0, lip);
	float crush = pow(1.0 - smoothstep(0.0, lip_w, out_m), 1.5) * (0.4 + 0.6 * vnoise(lpos.xz * 9.0)) * (0.55 + 0.55 * vnoise(lpos.xz * 26.0) + 0.35 * vnoise(lpos.xz * 61.0));
	// Cracks run beside the break and away from it, each on its own, and die out.
	float seam = 0.0;
	float loose = (1.0 - smoothstep(0.1, 0.95, out_m)) * lip;
	float along_c = abs(out_m - (0.16 + 0.5 * vnoise(vec2(s * 0.5 + sd * 9.0, 4.0)) + 0.09 * facet(s * 2.3 + sd * 4.0)));
	seam = (1.0 - smoothstep(0.008, 0.008 + px * 1.2, along_c)) * smoothstep(0.42, 0.6, vnoise(vec2(s * 0.8 + sd * 21.0, 11.0)));
	float base = floor(s / 0.8);
	for (int i = -1; i <= 1; i++) {
		float id = base + float(i) + sd * 40.0;
		float h = h11(id + 3.0);
		float sl = (base + float(i) + h) * 0.8 + (fract(h * 13.0) - 0.5) * 2.2 * out_m + (facet(out_m * 7.0 + id) - 0.5) * 0.12;
		float far = 0.2 + 0.75 * fract(h * 7.0);
		seam = max(seam, (1.0 - smoothstep(0.007, 0.007 + px * 1.2, abs(s - sl))) * (1.0 - smoothstep(far * 0.6, far, out_m)) * step(0.35, fract(h * 31.0)));
	}
	seam *= lip * step(0.0, out_m) * min(1.0, 0.04 / px);
	float hair_w = 0.02 + 0.025 * facet(s * 3.0);
	float hair = (1.0 - smoothstep(hair_w, hair_w + px, d)) * (1.0 - step(0.012, hw)) * min(1.0, 0.05 / px);

	vec3 col = vec3(0.4, 0.55, 0.66);
	float a = loose * 0.1 * (0.4 + ragged);
	col = mix(col, vec3(0.56, 0.78, 0.98), smoothstep(0.0, 0.5, crush));
	a = max(a, smoothstep(0.1, 0.34, crush) * 0.95);
	col = mix(col, vec3(0.03, 0.1, 0.15), seam * 0.8);
	a = max(a, seam * 0.75);
	vec3 n = normalize(vec3((vnoise(lpos.xz * 11.0) - 0.5) * crush, 1.0, (vnoise(lpos.xz * 11.0 + 9.0) - 0.5) * crush));
	float rough = mix(0.4, 0.85, crush);
	float spec = mix(0.3, 0.08, crush);
	// Its own blue: over black ice the thin rime took the tan of the giant's light.
	vec3 em = light * exp(-d / 0.1) * 0.25 * hair + vec3(0.012, 0.045, 0.095);

	vec3 in_c = mix(water, vec3(0.45, 0.6, 0.7), brash * 0.7);
	in_c = mix(in_c, floe_c, floe);
	vec3 in_n = normalize(vec3(-slope.x * along.x + slope.y * along.z, 1.0, -slope.x * along.z - slope.y * along.x));
	in_n = normalize(mix(in_n, vec3(0.0, 1.0, 0.0), max(floe, brash)));
	float in_r = mix(0.06, 0.6, max(floe, brash));
	in_c = mix(in_c, wall_c, wall);
	in_n = normalize(mix(in_n, vec3(0.0, 0.55, 0.0) - across * wall_sd * 0.8 + along * (plane - 0.5) * 1.1, wall));
	in_r = mix(in_r, 0.3, wall);
	vec3 in_e = mix(emit * (1.0 - floe) * (1.0 - brash * 0.6), wall_c * light * 0.16, wall);
	col = mix(col, in_c, hole);
	n = normalize(mix(n, in_n, hole));
	rough = mix(rough, in_r, hole);
	spec = mix(spec, mix(0.4, 0.08, max(max(floe, brash), wall)), hole);
	em = mix(em, in_e, hole);
	col = mix(col, vec3(0.015, 0.06, 0.09), hair);
	a = max(max(a, hole), hair) * reach;

	ALBEDO = col;
	NORMAL = normalize((VIEW_MATRIX * (MODEL_MATRIX * vec4(n, 0.0))).xyz);
	ROUGHNESS = rough;
	SPECULAR = spec;
	EMISSION = em;
	ALPHA = a * (1.0 - smoothstep(0.5 * width + 0.75, 0.5 * width + 1.05, abs(UV.y)));
}
