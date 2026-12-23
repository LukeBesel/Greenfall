shader_type spatial;
// The channel that opens at the chapter's end (lake_props.gd channel(), set_channel()): dark moving
// water between broken edges. UV = (metres along, metres across), TANGENT runs along, so the edges'
// walls are seen as deep as the eye stands. open 0 = a hairline, 1 = full width; upto = metres opened.
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx, shadows_disabled;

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
	vec3 water = mix(vec3(0.004, 0.014, 0.022), vec3(0.012, 0.05, 0.068), swirl);
	float under = exp(-max(nearest, 0.0) / 0.3);  // the ice's own blue shines into the water beside it
	vec3 emit = light * (0.05 * under + 0.022 * smoothstep(0.5, 0.95, swirl));
	// Floes going slowly with it.
	vec2 fq = vec2(q.x - TIME * 0.055, q.y) * 1.05 + vec2(seed, 0.4);
	vec4 fl = cells(fq);
	float mid_y = abs(q.y - fl.w / 1.05);
	float is_floe = step(0.52, fl.y) * step(mid_y, hw_far - 0.3) * step(0.3, hw_far);
	float fd = min(fl.x * 0.5, 0.5 - length(fl.zw) * 0.98 + (facet(atan(fl.w, fl.z) * 2.2 + fl.y * 50.0) - 0.5) * 0.22);
	float floe = smoothstep(0.03, 0.03 + px * 1.2, fd) * is_floe;
	float floe_rim = 1.0 - smoothstep(0.03, 0.12, fd);
	vec3 floe_c = mix(vec3(0.42, 0.56, 0.66), vec3(0.74, 0.83, 0.9), smoothstep(0.35, 0.7, vnoise(fq * 6.0)));
	floe_c = mix(floe_c, vec3(0.22, 0.42, 0.52), floe_rim * 0.75);
	float brash = smoothstep(0.62, 0.8, vnoise(vec2(q.x - TIME * 0.02, q.y) * 7.0) + under * 0.45 - 0.2) * step(0.1, hw_far);

	// The wall: clear blue ice, white and crushed at the top, wet and dark at the water.
	float t = clamp(z / max(thick, 0.01), 0.0, 1.0);
	float sc = s + es * z;
	vec3 wall_c = mix(vec3(0.5, 0.68, 0.78), vec3(0.035, 0.2, 0.3), smoothstep(0.0, 0.75, t + (facet(sc * 5.0 + wall_sd * 9.0) - 0.5) * 0.4));
	wall_c *= 0.75 + 0.5 * facet(sc * 3.3 + wall_sd * 5.0);

	// The top beside it: crushed white lip, thin cracks along it, a thaw-dark rim.
	float out_m = d - hw;
	float ragged = vnoise(lpos.xz * 2.2);
	float lip_w = (0.14 + 0.55 * ragged) * mix(0.25, 1.0, lip);
	float crush = pow(1.0 - smoothstep(0.0, lip_w, out_m), 1.5) * (0.4 + 0.6 * vnoise(lpos.xz * 9.0));
	vec4 pl = cells(lpos.xz * 1.5 + seed);
	float loose = (1.0 - smoothstep(0.15, 0.85, out_m + (pl.y - 0.5) * 0.6)) * lip;
	float seam = (1.0 - smoothstep(0.015, 0.03 + px * 1.6, pl.x)) * loose;
	float hair_w = 0.02 + 0.025 * facet(s * 3.0);
	float hair = (1.0 - smoothstep(hair_w, hair_w + px, d)) * (1.0 - step(0.012, hw)) * min(1.0, 0.05 / px);

	vec3 col = mix(vec3(0.35, 0.52, 0.64), vec3(0.6, 0.73, 0.82), pl.y);
	float a = loose * 0.45;
	col = mix(col, vec3(0.84, 0.91, 0.96), crush);
	a = max(a, crush * 0.9);
	col = mix(col, vec3(0.02, 0.07, 0.11), seam * 0.85);
	a = max(a, seam * 0.8);
	vec3 n = normalize(vec3((h11(pl.y * 71.0) - 0.5) * 0.3 * loose, 1.0, (h11(pl.y * 37.0) - 0.5) * 0.3 * loose));
	float rough = mix(0.4, 0.85, crush);
	float spec = 0.4;
	vec3 em = light * exp(-d / 0.1) * 0.25 * hair;

	vec3 in_c = mix(water, vec3(0.45, 0.6, 0.7), brash * 0.7);
	in_c = mix(in_c, floe_c, floe);
	vec3 in_n = normalize(vec3(-slope.x * along.x + slope.y * along.z, 1.0, -slope.x * along.z - slope.y * along.x));
	in_n = normalize(mix(in_n, vec3(0.0, 1.0, 0.0), max(floe, brash)));
	float in_r = mix(0.06, 0.6, max(floe, brash));
	in_c = mix(in_c, wall_c, wall);
	in_n = normalize(mix(in_n, vec3(0.0, 0.55, 0.0) - across * wall_sd * 0.8, wall));
	in_r = mix(in_r, 0.3, wall);
	vec3 in_e = mix(emit * (1.0 - floe) * (1.0 - brash * 0.6), wall_c * light * 0.16, wall);
	col = mix(col, in_c, hole);
	n = normalize(mix(n, in_n, hole));
	rough = mix(rough, in_r, hole);
	spec = mix(spec, 0.55, hole);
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
