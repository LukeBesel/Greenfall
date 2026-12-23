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

void fragment() {
	vec2 p = lpos.xz;
	vec2 m = (texture(mask, p / mask_m + 0.5).rg - 0.5) * 2.0 * mask_deep;
	float wide = vnoise(p * 0.55);
	float mid = vnoise(p * 1.9 + 5.0);
	float fine = vnoise(p * 8.0);
	float px = length(fwidth(p));
	float black = smoothstep(-0.12, 0.3, m.r + (wide - 0.5) * 1.1 + (mid - 0.5) * 0.4);
	float white = smoothstep(-0.2, 0.42, m.g + (wide - 0.5) * 1.1 + (mid - 0.5) * 0.7 + (fine - 0.5) * 0.7);
	black *= 1.0 - white;
	if (black + white < 0.004) {
		discard;
	}
	vec3 n = vec3(0.0, 1.0, 0.0);
	vec3 col = vec3(0.0);
	vec3 emit = vec3(0.0);
	float rough = 0.05;
	float spec = 0.6;
	if (black > 0.0) {
		vec3 v = normalize(lpos - leye);
		vec2 down = v.xz / max(-v.y, 0.16) * 0.7;  // sideways for each metre down, bent by the ice
		float deep = fbm((p + down * 0.7) * 0.33 + 4.0);
		vec3 c = mix(vec3(0.004, 0.011, 0.02), vec3(0.012, 0.045, 0.075), smoothstep(0.35, 0.75, deep));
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
		c = mix(c, vec3(0.2, 0.42, 0.52), sheet * 0.5);
		c = mix(c, vec3(0.66, 0.82, 0.9), top * 0.8);
		// Bubbles: gas let go from the lake bed, caught in flat white coins one above the other.
		float bub = 0.0;
		for (int k = 4; k >= 0; k--) {
			float z = 0.03 + 0.1 * float(k);
			vec2 q = (p + down * z) * 1.55;
			vec2 cell = floor(q);
			float h = h21(cell + 2.7);
			float many = smoothstep(0.5, 0.66, vnoise(cell * 0.23 + 9.0));
			vec2 at = 0.3 + 0.4 * vec2(h21(cell + 5.1), h21(cell + 8.9)) + (vec2(h21(cell + float(k) * 3.3), h21(cell - float(k) * 2.1)) - 0.5) * 0.12;
			float r = (0.05 + 0.13 * h21(cell + float(k) * 1.7)) * step(1.0 - many * 0.8, h);
			float d = length(fract(q) - at);
			float e = max(px * 1.55, 0.02);
			float a = (1.0 - smoothstep(r - e, r + e, d)) * step(0.001, r);
			a *= 0.55 + 0.45 * smoothstep(r * 0.3, r, d);  // clearer in the middle
			bub = mix(bub, 1.0 - 0.17 * float(k), a * (0.95 - 0.12 * float(k)));
		}
		c = mix(c, vec3(0.6, 0.77, 0.86), bub * 0.75);
		float dust = smoothstep(0.62, 0.95, fbm(p * vec2(0.8, 2.4) + 20.0)) * 0.3;
		c = mix(c, vec3(0.4, 0.5, 0.6), dust * 0.5);
		col = c;
		rough = 0.045 + dust * 0.6 + top * 0.3;
		n.xz += (vec2(vnoise(p * 1.1), vnoise(p * 1.1 + 31.0)) - 0.5) * 0.012;
	}
	if (white > 0.0) {
		vec4 g = cells(p * 3.1 + (vec2(fine, mid) - 0.5) * 0.5);
		vec4 s = cells(p * 11.0 + 3.0);
		float drift = fbm(p * vec2(0.7, 2.1) + 3.0);
		float snow = smoothstep(0.42, 0.68, drift + (fine - 0.5) * 0.2);
		float near = 1.0 - smoothstep(0.03, 0.14, px);
		float seam = (1.0 - smoothstep(0.03, 0.16 + px * 3.0, g.x)) * mix(0.35, 1.0, near);
		float pit = (1.0 - smoothstep(0.02, 0.2, s.x)) * near;
		vec3 c = mix(vec3(0.5, 0.6, 0.7), vec3(0.72, 0.8, 0.87), g.y * 0.6 + 0.4 * mid);
		c *= 1.0 - seam * 0.42 - pit * 0.14;
		c = mix(c, vec3(0.86, 0.91, 0.96), snow * 0.85);
		c *= 0.93 + 0.14 * vnoise(p * 23.0);
		vec2 tilt = (g.zw * 0.55 + (vec2(h11(g.y * 91.0), h11(g.y * 57.0)) - 0.5) * 0.5 + s.zw * 0.45 * near) * (1.0 - snow * 0.75);
		tilt += (vec2(vnoise(p * vec2(2.0, 6.0)), vnoise(p * vec2(2.0, 6.0) + 13.0)) - 0.5) * 0.5 * snow;
		col = mix(col, c, white / max(white + black, 0.001));
		n.xz += tilt * 0.55 * white;
		rough = mix(rough, 0.93, white);
		spec = mix(spec, 0.25, white);
	}
	ALBEDO = col;
	NORMAL = normalize((VIEW_MATRIX * (MODEL_MATRIX * vec4(normalize(n), 0.0))).xyz);
	ROUGHNESS = rough;
	SPECULAR = spec;
	ALPHA = clamp(black * 0.96 + white * 0.97, 0.0, 1.0);
}
