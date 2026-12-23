shader_type spatial;
// Black and white ice over the chapter's sheet (lake_props.gd patches()). mask: metres inside a patch's
// edge, r = black, g = white, 0.5 = the edge. Black ice is clear and thin: dark glass with a few long
// clean cracks one can look down into and columns of trapped bubbles. White ice is thick and dead:
// milky, crumbled, dusted with snow, nothing to look into.
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://planet/planets/rime/tales/lake_noise.gdshaderinc"

uniform sampler2D mask : filter_linear, repeat_disable, hint_default_black;
uniform float mask_m = 50.0;    // the mask's side in metres
uniform float mask_deep = 2.0;  // metres from the edge at which the mask is full

varying vec3 lpos;
varying vec3 leye;

void vertex() {
	lpos = VERTEX;
	leye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	POSITION = lifted(PROJECTION_MATRIX, (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

// A long clean crack every few metres across dir, seen from above: distance to it in metres.
float long_crack(vec2 p, vec2 dir, float gap, float seed) {
	float x = dot(p, dir) + (vnoise(p * 0.13 + seed) - 0.5) * 5.0 + (vnoise(p * 0.9 + seed) - 0.5) * 0.22;
	float c = x / gap;
	float i = floor(c);
	float at = 0.25 + 0.5 * h11(i + seed);
	return abs(fract(c) - at) * gap + step(h11(i * 3.7 + seed), 0.3) * 9.0;
}

// How high white ice stands at p, 0..1: ridged lumps with grit on them.
float crumbs(vec2 p, float near) {
	float a = 1.0 - abs(vnoise(p * 3.3) - 0.5) * 2.0;
	float b = 1.0 - abs(vnoise(p * 7.9 + 5.0) - 0.5) * 2.0;
	float c = vnoise(p * 19.0 + 2.0);
	return clamp(vnoise(p * 1.3 + 9.0) * 0.45 + a * b * 0.4 + (c - 0.5) * 0.3 * near, 0.0, 1.0);
}

void fragment() {
	vec2 p = lpos.xz;
	vec2 m = (texture(mask, p / mask_m + 0.5).rg - 0.5) * 2.0 * mask_deep;
	float wide = vnoise(p * 0.55);
	float mid = vnoise(p * 1.9 + 5.0);
	float fine = vnoise(p * 8.0);
	float px = length(fwidth(p));
	// Edges: black ice runs out in wind-combed tongues with a frosted seam, white ice crumbles away.
	float comb = vnoise(p * vec2(0.9, 3.4) + 17.0) - 0.5;
	float in_b = m.r + (wide - 0.5) * 1.3 + comb * 0.7 + (mid - 0.5) * 0.3;
	float black = smoothstep(-0.25, 0.4, in_b + (fine - 0.5) * 0.25);
	float white = smoothstep(-0.3, 0.45, m.g + (wide - 0.5) * 1.2 + (mid - 0.5) * 0.7 + (fine - 0.5) * 0.9);
	black *= 1.0 - white;
	if (black + white < 0.004) {
		discard;
	}
	vec3 n = vec3(0.0, 1.0, 0.0);
	vec3 col = vec3(0.0);
	vec3 emit = vec3(0.0);
	float rough = 0.05;
	float spec = 0.1;
	if (black > 0.0) {
		vec3 v = normalize(lpos - leye);
		vec2 down = v.xz / max(-v.y, 0.16) * 0.7;  // sideways for each metre down, bent by the ice
		float deep = fbm((p + down * 0.7) * 0.33 + 4.0);
		vec3 c = mix(vec3(0.005, 0.018, 0.031), vec3(0.026, 0.1, 0.15), smoothstep(0.38, 0.72, deep));
		// Cracks are thin sheets standing in the ice: pale at the top, fading as they go down.
		float sheet = 0.0;
		float top = 0.0;
		for (int k = 0; k < 5; k++) {
			float z = float(k) * 0.055;
			vec2 q = p + down * z;
			float d = min(long_crack(q, vec2(0.83, 0.56), 3.7, 11.0), long_crack(q, vec2(-0.42, 0.91), 5.3, 47.0));
			float w = 0.006 + 0.01 * float(k > 0);
			float a = (1.0 - smoothstep(w, w + max(px, 0.008), d)) * min(1.0, (w + 0.012) / max(px, 0.001));
			if (k == 0) {
				top = a;
			} else {
				sheet = max(sheet, a * (1.0 - z / 0.26) * (0.35 + 0.65 * vnoise(q * vec2(5.0, 5.0) + float(k))));
			}
		}
		c = mix(c, vec3(0.2, 0.42, 0.52), sheet * 0.38);
		c = mix(c, vec3(0.5, 0.66, 0.75), top * 0.7);
		// Bubbles: gas let go from the lake bed, caught as thin white discs one under the other,
		// many in one spot and none for metres.
		float bub = 0.0;
		for (int k = 5; k >= 0; k--) {
			float z = 0.02 + 0.075 * float(k);
			vec2 q = (p + down * z) * 2.6;
			vec2 cell = floor(q);
			float h = h21(cell + 2.7);
			float many = smoothstep(0.52, 0.8, vnoise(cell * 0.21 + 9.0));
			float here = step(1.0 - many * 0.95, h) * step(0.25, h21(cell + float(k) * 9.1));
			vec2 at = 0.3 + 0.4 * vec2(h21(cell + 5.1), h21(cell + 8.9)) + (vec2(h21(cell + float(k) * 3.3), h21(cell - float(k) * 2.1)) - 0.5) * 0.16;
			float size = h21(cell + float(k) * 1.7 + 0.5);
			float r = 0.035 + 0.17 * size * size;
			vec2 to = fract(q) - at;
			float d = length(to) * (1.0 + 0.09 * sin(atan(to.y, to.x) * 2.0 + h * 40.0));
			float e = max(px * 2.6, 0.03);
			float a = (1.0 - smoothstep(r - e, r + e, d)) * here * min(1.0, r / e);
			a *= 0.5 + 0.5 * smoothstep(r * 0.2, r * 0.9, d);
			bub = mix(bub, 1.0 - 0.16 * float(k), a * (0.8 - 0.1 * float(k)));
		}
		c = mix(c, vec3(0.5, 0.68, 0.78), bub * 0.8);
		c = mix(c, vec3(0.34, 0.47, 0.57), (1.0 - smoothstep(0.1, 0.75, in_b)) * (0.35 + 0.5 * fine));  // the rimed edge
		float dust = smoothstep(0.62, 0.95, fbm(p * vec2(0.8, 2.4) + 20.0)) * 0.6;
		c = mix(c, vec3(0.4, 0.5, 0.6), dust * 0.5);
		col = c;
		// The dark sky on glass, by hand: the sky's own picture would lay the giant's tan disc on it.
		float grazing = pow(1.0 - clamp(-v.y, 0.0, 1.0), 3.0);
		emit = vec3(0.018, 0.045, 0.075) * grazing * (0.7 + 0.6 * vnoise(p * vec2(0.35, 1.5) + 40.0));
		rough = 0.11 + dust * 0.6 + top * 0.3;
		n.xz += (vec2(vnoise(p * 1.1), vnoise(p * 1.1 + 31.0)) - 0.5) * 0.012;
	}
	if (white > 0.0) {
		// Old snow-ice: grit and crumbs frozen together, blown snow in long low tongues over it.
		float near = 1.0 - smoothstep(0.015, 0.09, px);
		vec3 h = vec3(crumbs(p, near), crumbs(p + vec2(0.03, 0.0), near), crumbs(p + vec2(0.0, 0.03), near));
		float drift = fbm(p * vec2(0.55, 1.9) + 3.0);
		float snow = smoothstep(0.4, 0.62, drift + (h.x - 0.4) * 0.35);
		vec3 c = mix(vec3(0.4, 0.51, 0.62), vec3(0.7, 0.79, 0.86), smoothstep(0.18, 0.6, h.x));
		c = mix(c, vec3(0.86, 0.91, 0.95), snow * 0.85);
		vec2 tilt = (h.x - h.yz) / 0.03 * 0.02 * (1.0 - snow * 0.6);
		col = mix(col, c, white / max(white + black, 0.001));
		n.xz += tilt * white;
		rough = mix(rough, 0.93, white);
		spec = mix(spec, 0.1, white);
	}
	EMISSION = emit * black + vec3(0.02, 0.028, 0.036) * white;
	ALBEDO = col;
	NORMAL = normalize((VIEW_MATRIX * (MODEL_MATRIX * vec4(normalize(n), 0.0))).xyz);
	ROUGHNESS = rough;
	SPECULAR = spec;
	ALPHA = clamp(black * 0.96 + white * 0.97, 0.0, 1.0);
}
