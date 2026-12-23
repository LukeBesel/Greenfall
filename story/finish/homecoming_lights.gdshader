shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// The lights that came back on, for the way home (story/finish/homecoming_worlds.gd): a thin shell over the
// globe. It works out the same coasts as planet_verdance / planet_tidewell, so every light stands on land.
// harbours: only right at the water, in clusters. k 0..1: they come on one after the other.
#include "res://art/shaders/planet_lib.gdshaderinc"

uniform float k = 0.0;
uniform bool harbours = false;
varying vec3 o_p;
varying vec3 w_n;

void vertex() {
	o_p = VERTEX;
	w_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// Points on a jittered grid: x how bright, y when it comes on (0..1).
vec2 points(vec3 p, float n, float size) {
	vec3 q = p * n;
	vec3 c = floor(q);
	vec2 best = vec2(0.0, 1.0);
	for (int i = 0; i < 8; i++) {
		vec3 o = c + vec3(float(i & 1), float((i >> 1) & 1), float((i >> 2) & 1)) - vec3(0.5);
		o = floor(o + vec3(0.5));
		vec3 r = pl_hash3(o + 3.0);
		if (r.x < 0.45) {
			continue;  // no even grid of lamps
		}
		// The point is dropped onto the ball, else most of them lie under or over it.
		vec3 at = normalize(o + 0.02 + 0.96 * r.yzx) * n;
		float d = length(at - q);
		float px = max(fwidth(q.x) + fwidth(q.y) + fwidth(q.z), 0.001) * 0.45;
		float s = max(size, px);
		float b = (exp(-d * d / (s * s)) * min(1.0, size * size / (px * px) + 0.25) + 0.12 * exp(-d * d / (s * s * 9.0))) * (0.12 + 0.88 * r.y * r.y);
		if (b > best.x) {
			best = vec2(b, r.z);
		}
	}
	return best;
}

void fragment() {
	vec3 p = normalize(o_p);
	float on_land;
	float where;
	if (harbours) {
		vec3 wv = pl_warp(p * 1.6 + seed, 4) * 1.2;
		vec4 sea = pl_fbmd(p * 1.4 + wv + seed, 5, 0.5, 0.0);
		vec4 r = pl_ridged(p * 2.4 + wv * 1.4 + 3.0, 4);
		vec4 isl = pl_fbmd(p * 11.0 + wv * 2.0, 4, 0.5, 0.6);
		float ih = smoothstep(0.55, 0.85, r.x) * 0.7 + isl.x * 0.55 + smoothstep(0.35, 0.6, sea.x) * 0.5 - 0.52;
		on_land = smoothstep(-0.05, 0.0, ih) * (1.0 - smoothstep(0.06, 0.18, ih));
		where = 0.1 + smoothstep(0.38, 0.5, pl_fbm(p * 9.0 + 5.0, 3));
	} else {
		vec3 q = p * 1.45 + vec3(seed, seed * 0.7, -seed);
		vec3 wv = pl_warp(q * 1.3, 4) * 1.1;
		float h = pl_fbmd(q + wv, 6, 0.5, 0.6).x - 0.02;
		on_land = smoothstep(0.0, 0.012, h) * (1.0 - 0.92 * smoothstep(0.03, 0.2, h));
		where = 0.03 + smoothstep(0.46, 0.66, pl_fbm(p * 11.0 + 2.0, 3));
	}
	vec2 big = points(p, 74.0, 0.1);
	vec2 small = points(p + 0.013, 210.0, 0.2);
	float on_big = smoothstep(big.y * 0.8, big.y * 0.8 + 0.2, k);
	float on_small = smoothstep(small.y * 0.8, small.y * 0.8 + 0.2, k);
	float night = 1.0 - pl_daylight(normalize(w_n));
	if (harbours) {  // small islands: their lamps are lit from dusk on, or nobody would see them
		night = 3.0 * (1.0 - smoothstep(0.25, 0.6, dot(normalize(w_n), normalize(sun_a_dir))));
	}
	float amount = (big.x * on_big * 1.1 + small.x * on_small * 1.7) * on_land * where * night;
	float glow = smoothstep(0.0, 1.0, where) * on_land * 0.07 * k * night;
	ALBEDO = vec3(1.0, 0.72, 0.4) * (amount * 1.7 + glow);
}
