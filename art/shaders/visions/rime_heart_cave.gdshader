shader_type spatial;
// The sea under Rime's ice (story/visions/rime_heart.gd): its floor and chimneys of dark mineral, and
// the blue ice above. It has no sun: the warm vents below are the light, worked out here, and the
// water between turns everything amber low down and blue high up.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "res://art/shaders/vision_noise.gdshaderinc"
uniform int mode = 0;            // 0 the floor, 1 chimneys (COLOR.r: how near the hot mouth), 2 the ice, 3 the water behind it all
uniform float base_y = 4000.0;   // the floor's height in the world
uniform float top = 46.0;        // the ice, above the floor
uniform vec4 vents[6];           // x, height, z, strength
uniform vec4 touch = vec4(0.0);  // where a creature's light meets the ice: x, z, how far it has spread, strength
varying vec3 wp;
varying vec3 wn;
varying float hot;

float floor_h(vec2 p) {
	float h = 1.3 * sin(p.x * 0.07 + 0.8) * cos(p.y * 0.06) + 0.5 * sin(p.x * 0.23 + p.y * 0.17);
	h += (vn2(p * 0.16) - 0.5) * 3.0 + (vn2(p * 0.5) - 0.5) * 1.0;
	for (int i = 0; i < 6; i++) {
		vec2 d = p - vents[i].xz;
		h += 3.6 * exp(-dot(d, d) / 46.0);
	}
	return h;
}

// Melted from below into wide cups with soft keels between them.
float ice_h(vec2 p) {
	vec2 q = p + 5.0 * vec2(vn2(p * 0.07), vn2(p * 0.07 + 9.0));
	float cup = abs(sin(q.x * 0.17) * cos(q.y * 0.14 + 0.4));
	return top + 2.4 * sqrt(cup + 0.14) - 2.2 + (vn2(p * 0.028) - 0.5) * 9.0 * smoothstep(20.0, 60.0, length(p - vec2(2.0, -16.0)));
}

// The cups the warm water melts into the ice: xy the slope, z how near the keel between two of them.
vec3 cups(vec2 p) {
	p = p * vec2(0.17, 0.22) + 0.55 * vec2(vn2(p * 0.13), vn2(p * 0.13 + 17.0));
	vec2 i = floor(p);
	vec2 f = p - i;
	// Every cup's floor counts by how close it is, so they run into each other without a hard line.
	vec2 best = vec2(0.0);
	float sum = 0.0;
	float most = 0.0;
	for (int k = 0; k < 9; k++) {
		vec2 o = vec2(float(k % 3), float(k / 3)) - 1.0;
		vec2 c = o + 0.12 + 0.76 * vec2(vh21(i + o), vh21(i + o + 41.0)) - f;
		float w = exp(-dot(c, c) * 17.0);
		best += c * w;
		sum += w;
		most = max(most, w);
	}
	return vec3(best / max(sum, 1e-6), most / max(sum, 1e-6) - 0.5);
}

float height(vec2 p) {
	return mode == 2 ? ice_h(p) : floor_h(p);
}

// The Compatibility renderer shows unshaded colour as it is, the others brighten the dark end: this
// brings them to the same deep water.
vec3 grade(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return c;
#else
	return pow(max(c, vec3(0.0)), vec3(1.72)) * 0.6;
#endif
}

vec3 water(float h) {
	vec3 c = mix(vec3(0.38, 0.185, 0.07), vec3(0.085, 0.112, 0.135), smoothstep(0.0, 0.42, h));
	return mix(c, vec3(0.02, 0.1, 0.19), smoothstep(0.4, 0.95, h));
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	hot = 0.0;
	if (mode == 1 || mode == 3) {
		wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
		hot = COLOR.r;
	} else {
		// The sheet's squares are small under the camera and grow towards the end of sight.
		vec2 c = MODEL_MATRIX[3].xz;
		vec2 d = (wp.xz - c) / 300.0;
		wp.xz = c + d * 300.0 * (0.2 + 0.8 * dot(d, d));
		float e = 0.6;
		float h = height(wp.xz);
		wn = normalize(vec3(h - height(wp.xz + vec2(e, 0.0)), e, h - height(wp.xz + vec2(0.0, e))));
		wn *= mode == 2 ? -1.0 : 1.0;
		wp.y = base_y + h;
		VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
	}
}

void fragment() {
	vec3 p = wp - vec3(0.0, base_y, 0.0);
	vec3 eye = CAMERA_POSITION_WORLD - wp;
	float dist = length(eye);
	vec3 v = eye / max(dist, 0.001);
	float near = 1.0 - smoothstep(25.0, 90.0, dist);
	// A rough skin: the slope of some noise, laid over the smooth normal.
	vec3 q = p * (mode == 2 ? 0.55 : 1.3);
	float b0 = vn3(q) + 0.5 * vn3(q * 2.7);
	vec3 g = vec3(vn3(q + vec3(0.25, 0.0, 0.0)) + 0.5 * vn3((q + vec3(0.25, 0.0, 0.0)) * 2.7) - b0, 0.0,
		vn3(q + vec3(0.0, 0.0, 0.25)) + 0.5 * vn3((q + vec3(0.0, 0.0, 0.25)) * 2.7) - b0);
	vec3 n = normalize(wn - g * (mode == 2 ? 0.3 : 1.5) * (0.25 + 0.75 * near));
	// The vents' light.
	vec3 warm = vec3(0.0);
	float close = 0.0;
	for (int i = 0; i < 6; i++) {
		vec3 d = vents[i].xyz + vec3(0.0, 2.5, 0.0) - p;
		float l2 = dot(d, d);
		float w = clamp(dot(n, d / sqrt(l2 + 0.01)) * 0.75 + 0.25, 0.0, 1.0);
		warm += mix(vec3(1.0, 0.45, 0.15), vec3(1.0, 0.64, 0.32), exp(-l2 / 90.0)) * w * vents[i].w / (1.0 + l2 / 55.0);
		close += exp(-dot(d.xz, d.xz) / 34.0) * vents[i].w;
	}
	float h = p.y / top;
	vec3 c = vec3(0.0);
	if (mode == 2) {
		float thin = vfbm(p.xz * 0.045 + 3.0);
		vec3 ice = mix(vec3(0.014, 0.075, 0.17), vec3(0.10, 0.36, 0.56), smoothstep(0.3, 0.72, thin));
		vec3 cu = cups(p.xz);
		vec3 cu2 = cups(p.xz * 3.1 + 60.0);
		float cup = smoothstep(0.0, 0.5, cu.z);
		vec3 soft = normalize(wn + vec3(cu.x, 0.0, cu.y) * 1.1);
		n = normalize(n + vec3(cu.x, 0.0, cu.y) * 1.25 + vec3(cu2.x, 0.0, cu2.y) * 0.35 * near);
		ice *= 0.7 + 0.45 * cup;
		ice += vec3(0.1, 0.24, 0.33) * (1.0 - smoothstep(0.0, 0.3, cu.z)) * (0.2 + 0.5 * thin);
		ice *= 0.5 + 1.1 * clamp(n.x * 0.8 - n.z * 0.6 + 0.4, 0.0, 1.4);
		// Long fractures in three directions, each broken off here and there.
		float wob = vn2(p.xz * 0.11) * 0.34 + vn2(p.xz * 0.43) * 0.07;
		vec3 fam = vec3(dot(p.xz, vec2(0.047, 0.021)), dot(p.xz, vec2(-0.019, 0.053)), dot(p.xz, vec2(0.05, -0.062))) + wob * vec3(1.0, -0.8, 1.2);
		vec3 ln = abs(fract(fam) - 0.5);
		vec3 on = smoothstep(vec3(0.42), vec3(0.6), vec3(vn2(p.xz * 0.06 + 31.0), vn2(p.xz * 0.07 + 57.0), vn2(p.xz * 0.09 + 83.0)));
		float crack = dot(on, (1.0 - smoothstep(vec3(0.0), vec3(0.007), ln)) * 0.8 + 0.22 * (1.0 - smoothstep(vec3(0.0), vec3(0.05), ln))) * (0.35 + 0.65 * near);
		ice += vec3(0.16, 0.34, 0.44) * crack * 0.42;
		ice += vec3(0.25, 0.5, 0.62) * pow(clamp(1.0 - abs(dot(n, v)), 0.0, 1.0), 4.0) * 0.22;
		ice += warm * vec3(0.8, 0.62, 0.5) * 1.6 * (0.5 + 0.5 * cup);
		// Wet and smooth: the vents and the creature under it glint in it.
		vec3 lamp = vec3(touch.x, top - 9.0, touch.y) - p;
		vec3 hv = normalize(normalize(lamp) + v);
		vec3 hw = normalize(normalize(vec3(4.0, 6.0, -27.0) - p) + v);
		ice += vec3(1.0, 0.72, 0.45) * pow(max(dot(n, hv), 0.0), 60.0) * 0.42 / (1.0 + dot(lamp, lamp) / 260.0);
		ice += vec3(0.75, 0.72, 0.7) * pow(max(dot(n, hw), 0.0), 38.0) * 0.12;
		float bub = vn3(p * 4.3);
		ice += vec3(0.2, 0.4, 0.5) * smoothstep(0.8, 0.95, bub) * smoothstep(0.45, 0.7, thin) * near * 0.2;
		// The creature's light, going out through the ice.
		vec2 td = p.xz - touch.xy;
		float r = length(td) + (thin - 0.5) * 7.0 + (vn2(p.xz * 0.5) - 0.5) * 1.6;
		float s = max(touch.z, 0.1);
		float in_ = exp(-r * abs(r) / (s * s));
		float ring = (r - s * 1.15) / (1.2 + s * 0.22);
		float front = exp(-ring * ring);
		vec3 gl = mix(vec3(0.46, 0.4, 0.62), vec3(1.0, 0.62, 0.27), smoothstep(0.0, 0.5, in_));
		ice = mix(ice, ice * vec3(1.0, 0.6, 0.35), in_ * touch.w);
		ice += gl * (in_ * 1.25 + front * 0.14) * (0.7 + 0.6 * clamp(0.4 - dot(soft.xz, td / max(length(td), 2.5)), 0.0, 1.2) + 0.15 * crack) * touch.w;
		c = ice;
	} else if (mode < 2) {
		float grain = vn3(p * 3.1) * 0.6 + vn3(p * 0.7) * 0.6;
		vec3 rock = mix(vec3(0.07, 0.07, 0.085), vec3(0.34, 0.27, 0.21), smoothstep(0.3, 0.9, grain));
		// Pale mineral crust where the warm water comes out.
		rock = mix(rock, vec3(0.62, 0.5, 0.36), clamp(close * 0.55 + hot * 0.12, 0.0, 0.8) * smoothstep(0.35, 0.75, vn3(p * 1.1 + 4.0)));
		vec3 cold = vec3(0.05, 0.12, 0.2) * (0.45 + 0.55 * n.y);
		c = rock * (warm * 3.4 + cold * (mode == 1 ? 4.0 : 2.0));
		c += vec3(0.05, 0.13, 0.2) * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 3.0) * 0.6;
		if (mode == 0) {
			float cr = abs(vfbm(p.xz * 0.19 + 2.0) - 0.5);
			float vein = 1.0 - smoothstep(0.0, 0.03, cr);
			c += (vec3(1.0, 0.42, 0.1) * vein * 1.3 + vec3(1.0, 0.72, 0.38) * vein * vein * vein * 0.8) * clamp(close, 0.0, 1.0);
		}
		c += vec3(1.0, 0.55, 0.2) * pow(hot, 5.0) * 0.5;
	}
	float f = 1.0 - exp(-dist * 0.0125);
	// Far away floor and ice both run out into the same water, warm at the bottom and blue at the top.
	float end = mix(0.27, 0.8, smoothstep(-0.03, 0.1, -v.y));
	float mid = clamp(mix(h, mode == 3 ? end : mix(0.27, 0.8, step(1.5, float(mode))), 0.15 + 0.85 * smoothstep(60.0, 220.0, dist)), 0.0, 1.0);
	mid = mode == 3 ? end : mid;
	ALBEDO = grade(mix(c, water(mid), f));
}
