shader_type spatial;
// Rime's clear night in "The lake that never froze": stars, a slow aurora and the pale giant low
// over the trees (after planet/planets/rime/rime_sky.gdshader). The dome draws it and the lake
// mirrors it with the same function, so both always agree. In the mirror the shores come from a
// small painted panorama and the animals from the lines of their own limbs.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "res://art/shaders/vision_noise.gdshaderinc"

const int LIMBS = 13;
const int BEASTS = 4;
const int RINGS = 12;

uniform bool mirror = false;
uniform float now = 0.0;
uniform vec3 zenith : source_color = vec3(0.06, 0.1, 0.2);
uniform vec3 low : source_color = vec3(0.2, 0.34, 0.42);
uniform vec3 giant_dir = vec3(-0.23, 0.25, -1.0);
uniform float giant_r = 0.125;
uniform vec3 giant_light = vec3(-0.55, 0.62, 0.45);
uniform vec3 band_a : source_color = vec3(0.86, 0.78, 0.64);
uniform vec3 band_b : source_color = vec3(0.52, 0.66, 0.68);
uniform vec3 band_c : source_color = vec3(0.68, 0.56, 0.62);
uniform vec3 aurora_lo : source_color = vec3(0.25, 1.0, 0.72);
uniform vec3 aurora_hi : source_color = vec3(0.3, 0.45, 1.0);
uniform float aurora = 0.5;

// The mirror.
uniform sampler2D shores : source_color, filter_linear, repeat_disable;
uniform vec4 shores_at = vec4(1.1, 0.7, 60.0, 0.0);   // half width, height (radians), how far (m)
uniform vec3 eye = vec3(0.0);                          // where the panorama was painted from
uniform vec3 deep : source_color = vec3(0.03, 0.09, 0.11);
uniform vec4 rings[RINGS];                             // x, z, born, strength
uniform vec4 beast[BEASTS];                            // foot x, z and the way it faces (x, z)
uniform vec4 limb[LIMBS * BEASTS];                     // from and to: metres along, metres up
uniform float thick[LIMBS * BEASTS];
uniform vec3 coat : source_color = vec3(0.32, 0.35, 0.38);
uniform vec3 frost : source_color = vec3(0.7, 0.8, 0.86);

varying vec3 at;

void vertex() {
	at = mirror ? (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz : VERTEX;
}

float star(vec3 d, float scale, float density, float size) {
	vec3 p = d * scale;
	vec3 i = floor(p);
	float h = vh31(i);
	if (h < 1.0 - density) {
		return 0.0;
	}
	vec3 s = vec3(vh31(i + 1.3), vh31(i + 12.7), vh31(i + 24.1)) * 0.5 + 0.25;
	float b = (h - 1.0 + density) / density;
	float r = length(fract(p) - s) / (size * (0.6 + 0.6 * b));
	return max(1.0 - r, 0.0) * (0.25 + 2.0 * b * b * b);
}

// One hanging curtain: its hem wanders with the bearing, its light stands up in soft rays.
vec3 curtain(float az, float el, float hem, float seed, float tall) {
	float t = now * 0.05;
	float x = az + 0.09 * sin(az * 5.0 + t + seed) + 0.03 * sin(az * 13.0 - t * 1.3 + seed * 2.0);
	float h = el - hem - 0.055 * sin(az * 3.1 + seed + t * 0.5) - 0.025 * sin(az * 8.3 - t * 0.8 + seed * 3.0);
	if (h < -0.02) {
		return vec3(0.0);
	}
	float lean = x - h * 0.12;
	float ray = vn2(vec2(lean * 34.0 + seed * 9.0, t * 1.1)) * 0.6 + vn2(vec2(lean * 85.0, t * 1.6 + seed)) * 0.4;
	float fold = smoothstep(0.2, 0.75, vn2(vec2(x * 3.6 + seed * 5.0, t * 0.6)));
	float reach_ = tall * (0.6 + 0.8 * ray);
	float m = smoothstep(-0.02, 0.025, h) * exp(-max(h, 0.0) / reach_);
	vec3 c = mix(aurora_lo, aurora_hi, smoothstep(0.02, tall * 2.2, h));
	return c * m * (0.35 + 0.9 * ray) * fold;
}

// soft: how far the water spreads the stars; the smallest are lost in it.
vec3 night(vec3 d, float soft) {
	float el = max(d.y, 0.0);
	vec3 c = mix(zenith, low, exp(-el * 6.5));
	vec3 g = normalize(giant_dir);
	float gd = dot(d, g);
	c += vec3(0.2, 0.26, 0.28) * (pow(max(gd, 0.0), 24.0) * 0.16 + pow(max(gd, 0.0), 160.0) * 0.2);
	float q = gd * gd - 1.0 + giant_r * giant_r;
	float veil = 1.0;  // 0 where the giant hides the stars
	float thin = 1.0;  // the aurora hangs in front of it, pale against its bright side
	if (gd > 0.0 && q > 0.0) {
		vec3 n = (d * (gd - sqrt(q)) - g) / giant_r;
		vec3 pole = normalize(vec3(0.3, 0.93, 0.18));
		float lat = dot(n, pole);
		float lon = atan(dot(n, cross(pole, vec3(0.0, 0.0, 1.0))), n.z);
		float turb = vfbm(vec2(lon * 2.0 + now * 0.003, lat * 12.0)) - 0.5;
		float bands = lat * 9.0 + turb * 1.1;
		vec3 a = mix(mix(band_a, band_b, 0.5 + 0.5 * sin(bands * 3.1)), band_c, (0.5 + 0.5 * sin(bands * 1.3 + 1.7)) * 0.45);
		float lit = smoothstep(-0.25, 0.75, dot(n, normalize(giant_light)));
		float limb_ = pow(clamp(dot(n, -d), 0.0, 1.0), 0.4);
		vec3 body = mix(a, vec3(dot(a, vec3(0.33))), 0.25) * lit * 1.15 * limb_ + c * (1.0 - 0.7 * lit);
		float edge = smoothstep(0.0, giant_r * giant_r * 0.05, q);
		// The thin air lies over its foot.
		c = mix(c, mix(body, c, 0.12 + 0.5 * exp(-el * 14.0)), edge);
		veil = 0.0;
		thin = 1.0 - 0.75 * lit * edge;
	}
	float up = smoothstep(0.03, 0.25, el) * veil;
	float s = star(d, 62.0, 0.1, 0.17 + 0.09 * soft) * (1.0 + soft) + star(d.yzx, 150.0, 0.16, 0.24) * 0.3 * (1.0 - soft) + star(d.zxy, 105.0, 0.09, 0.21) * 0.5 * (1.0 - soft);
	c += vec3(0.8, 0.9, 1.0) * s * up;
	float band = dot(d, normalize(vec3(0.62, 0.55, 0.5)));
	c += vec3(0.05, 0.07, 0.1) * exp(-band * band * 22.0) * vfbm(d.xz * 7.0) * up;
	float az = atan(d.x, -d.z);
	c += (curtain(az, el, 0.2, 1.7, 0.085) + curtain(az, el, 0.31, 4.4, 0.12) * 0.6) * aurora * thin;
	return c;
}

float ripple(vec2 p) {
	return vn2(p * vec2(0.5, 0.9) + now * vec2(0.12, 0.2)) + 0.45 * vn2(p * vec2(1.5, 2.3) - now * vec2(0.22, 0.13));
}

void fragment() {
	if (!mirror) {
		ALBEDO = night(normalize(at), 0.0);
	} else {
		vec3 to = at - CAMERA_POSITION_WORLD;
		float far = length(to);
		vec3 v = to / far;
		vec2 p = at.xz;
		float h = ripple(p);
		vec2 g = vec2(ripple(p + vec2(0.3, 0.0)) - h, ripple(p + vec2(0.0, 0.3)) - h) / 0.3 * 0.016 / (1.0 + far * 0.035);
		float crest = 0.0;
		for (int i = 0; i < RINGS; i++) {
			float age = now - rings[i].z;
			vec2 o = p - rings[i].xy;
			float r = length(o);
			float x = r - age * 0.62;
			float w = 0.25 + 0.17 * age;
			if (rings[i].w > 0.0 && age > 0.0 && abs(x) < w * 2.4) {
				float wave = cos(x * 9.0) * exp(-x * x / (w * w)) * rings[i].w * exp(-age * 0.45) / (1.0 + r * 0.35) * smoothstep(0.0, 0.3, age);
				g += o / max(r, 0.05) * wave * 0.17;
				crest += wave;
			}
		}
		vec3 n = normalize(vec3(-g.x, 1.0, -g.y));
		vec3 r = reflect(v, n);
		r.y = abs(r.y);
		vec3 c = night(r, 0.6);
		// The shores, as the eye under the mirror sees them.
		vec3 s = r * shores_at.z + (CAMERA_POSITION_WORLD - eye) * vec3(1.0, -1.0, 1.0);
		vec2 uv = vec2(atan(s.x, -s.z) / shores_at.x * 0.5 + 0.5, 1.0 - atan(s.y, length(s.xz)) / shores_at.y);
		vec4 land = textureLod(shores, uv, 0.0);
		c = mix(c, land.rgb, land.a * smoothstep(0.0, 0.03, uv.y));
		for (int b = 0; b < BEASTS; b++) {
			vec2 f = beast[b].zw;
			vec2 side = vec2(-f.y, f.x);
			vec2 o = beast[b].xy - p;
			float k = dot(o, side) / dot(r.xz, side);
			vec2 q = vec2(dot(r.xz * k - o, f), r.y * k);
			if (k > 0.0 && k < 60.0 && abs(q.x) < 3.2 && q.y < 4.0) {
				float d = 1.0;
				float top = 0.0;
				for (int i = 0; i < LIMBS; i++) {
					vec4 l = limb[b * LIMBS + i];
					vec2 ab = l.zw - l.xy;
					vec2 ap = q - l.xy;
					vec2 e = ap - ab * clamp(dot(ap, ab) / max(dot(ab, ab), 0.0001), 0.0, 1.0);
					float m = length(e) - thick[b * LIMBS + i];
					if (m < d) {
						top = e.y / max(thick[b * LIMBS + i], 0.01);
					}
					float mixed = max(0.1 - abs(m - d), 0.0) * 10.0;
					d = min(m, d) - mixed * mixed * 0.025;
				}
				vec3 fur = mix(coat * 0.55, frost, smoothstep(0.0, 1.2, top) * 0.4);
				c = mix(c, fur, smoothstep(0.03, -0.02, d) * 0.92);
			}
		}
		float fres = 0.04 + 0.96 * pow(1.0 - clamp(dot(-v, n), 0.0, 1.0), 5.0);
		c = mix(deep, c, clamp(0.42 + fres * 0.75, 0.0, 0.94));
		ALBEDO = c + vec3(0.1, 0.15, 0.16) * max(crest, 0.0) * 0.35;
	}
}
