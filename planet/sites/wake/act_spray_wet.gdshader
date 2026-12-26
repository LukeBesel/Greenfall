shader_type spatial;
// Ground that water has fallen on (act_spray.gd): it darkens outward from where the water lands, a
// film stands on it while more comes, then it dries from the edge in. `basin` draws standing water
// in a trough instead. UV2 is metres from the landing place.
render_mode depth_draw_never, shadows_disabled;
#include "res://planet/sites/wake/act_spray.gdshaderinc"

uniform float reach = 0.0;    // metres the wet has spread
uniform float dry = 0.0;      // 0 wet .. 1 gone
uniform float falling = 0.0;  // how hard water lands here now
uniform float basin = 0.0;
uniform float basin_r = 0.0;  // a round trough's radius, 0: the mesh is its shape
uniform vec2 hit = vec2(0.0); // where in the trough it lands

void fragment() {
	vec2 p = UV2;
	float r = length(p);
	// Rings from the landing place, and small ones where stray drops fall.
	vec2 d = p - hit * basin;
	float rd = length(d);
	float wave = sin(rd * 19.0 - t * 13.0) * exp(-rd * mix(2.6, 1.3, basin)) * falling;
	vec2 cell = floor(p * 3.2);
	vec2 off = vec2(h21(cell), h21(cell + 5.3)) * 0.6 + 0.2;
	float beat = fract(t * 1.5 + h21(cell + 9.1));
	vec2 e = fract(p * 3.2) - off;
	float le = length(e);
	float drop = sin((le - beat * 0.4) * 60.0) * exp(-abs(le - beat * 0.4) * 24.0) * (1.0 - beat) * falling * smoothstep(1.7, 0.5, rd);
	vec2 slope = normalize(d + 1e-4) * wave * 0.34 + normalize(e + 1e-4) * drop * 0.28;
	slope += (vec2(vn(p * 5.0 + t * 0.7), vn(p * 5.0 - t * 0.6 + 7.0)) - 0.5) * 0.09 * (0.3 + falling);
	vec3 up = NORMAL;
	vec3 sx = normalize((VIEW_MATRIX * vec4(MODEL_MATRIX[0].xyz, 0.0)).xyz);
	vec3 sz = normalize((VIEW_MATRIX * vec4(MODEL_MATRIX[2].xyz, 0.0)).xyz);
	float ragged = (vn(p * 1.5 + 3.0) - 0.5) * 0.85 + (vn(p * 4.3) - 0.5) * 0.34 + (vn(p * 11.0) - 0.5) * 0.12;
	float edge = reach * (1.0 - 0.75 * dry);
	float damp = (1.0 - smoothstep(edge - 0.22, edge + 0.05, r + ragged)) * step(0.02, reach);
	// Splashes land past the edge too: single dark spots.
	vec2 sc = floor(p * 6.5);
	vec2 so = vec2(h21(sc + 2.0), h21(sc + 13.0)) * 0.6 + 0.2;
	float spot = smoothstep(0.24, 0.13, length(fract(p * 6.5) - so) / (0.4 + 0.9 * h21(sc + 21.0)));
	spot *= step(h21(sc + 31.0), 0.5 * smoothstep(reach + 0.8, reach - 0.1, r)) * step(0.3, reach) * (1.0 - smoothstep(0.0, 0.35, dry));
	damp = max(damp, spot * 0.75);
	float low = vn(p * 1.9 + 17.0) * 0.6 + vn(p * 4.7) * 0.4;
	float film = damp * smoothstep(edge, edge * 0.35, r + ragged * 0.6) * smoothstep(0.3 + dry * 1.4, 0.62 + dry * 1.4, low + 0.35 * falling);
	film = mix(film, 1.0, basin);
	vec3 n = normalize(up + (sx * slope.x + sz * slope.y) * film);
	float graze = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.0);
	vec3 mirror = mix(sky_zen, sky_hor, clamp(graze * 1.6, 0.0, 1.0));
	ALBEDO = mix(vec3(0.05, 0.043, 0.037), mix(vec3(0.03, 0.036, 0.038), vec3(0.05, 0.14, 0.15), basin), film);
	EMISSION = mirror * film * (0.05 + 0.5 * graze) + sky_hor * max(wave + drop, 0.0) * film * 0.3;
	ROUGHNESS = mix(0.6, 0.06, film);
	SPECULAR = 0.55;
	NORMAL = n;
	float shape = basin_r > 0.0 ? smoothstep(basin_r, basin_r - 0.04, length(p)) : 1.0;
	ALPHA = mix(damp * mix(0.62, 0.8, film) * (1.0 - smoothstep(0.55, 1.0, dry)), shape * 0.86 * (1.0 - dry), basin);
}
