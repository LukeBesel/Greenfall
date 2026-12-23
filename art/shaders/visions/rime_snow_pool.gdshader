shader_type spatial;
// The hot pools: clear turquoise over pale sinter, small ripples from the warm water rising, and
// the evening sky and the lamps lying on top. A pool that cools goes still and dark, then skins over.
//   UV.x 0 middle .. 1 rim   UV.y its own number
render_mode unshaded, shadows_disabled;
#include "res://art/shaders/vision_noise.gdshaderinc"
#include "res://art/shaders/vision_sky.gdshaderinc"
uniform float now = 0.0;
uniform float still = 0.0;       // 0 warm .. 1 no longer moving
uniform float ice = 0.0;         // 0 open .. 1 skinned over from the rim
uniform vec3 deep : source_color = vec3(0.02, 0.3, 0.36);
uniform vec3 shallow : source_color = vec3(0.2, 0.68, 0.64);
uniform vec3 sinter : source_color = vec3(0.62, 0.68, 0.58);
uniform vec3 lamp : source_color = vec3(1.0, 0.66, 0.34);
uniform vec3 lamps[8];           // where the lights stand, world metres
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float swell(vec2 p) {
	return vn2(p * 2.5 + vec2(now * 0.35, now * 0.2)) + vn2(p * 6.1 - vec2(now * 0.5, -now * 0.4)) * 0.45;
}

void fragment() {
	vec3 v = normalize(wp - CAMERA_POSITION_WORLD);
	float e = 0.12;
	float h = swell(wp.xz);
	vec2 g = vec2(swell(wp.xz + vec2(e, 0.0)) - h, swell(wp.xz + vec2(0.0, e)) - h) / e;
	vec3 n = normalize(vec3(-g.x, 0.0, -g.y) * 0.034 * (1.0 - 0.94 * still) + vec3(0.0, 1.0, 0.0));
	vec3 r = reflect(v, n);
	r.y = abs(r.y);
	float f = 0.03 + 0.97 * pow(1.0 - clamp(dot(-v, n), 0.0, 1.0), 5.0);
	float m = vfbm(wp.xz * 0.7 + UV.y * 3.0);
	float edge = UV.x + (m - 0.5) * 0.3 * (1.0 - UV.x * 0.6);
	vec3 c = mix(deep, shallow, smoothstep(0.15, 0.85, edge));
	c = mix(c, sinter, smoothstep(0.8, 1.02, edge) * 0.7);
	c *= 0.85 + 0.12 * (h - 0.7) * (1.0 - still);
	c *= mix(1.0, 0.42, still);
	c = mix(c, vsky(normalize(r + vec3(0.0, 0.4 * still, 0.0)), now, 0.0), clamp(f * 1.15, 0.0, 0.85));
	float l = 0.0;
	for (int i = 0; i < 8; i++) {
		vec3 d = normalize(lamps[i] - wp);
		vec2 o = vec2(d.x * r.z - d.z * r.x, d.y - r.y);
		l += exp(-o.x * o.x * 2600.0 - o.y * o.y * 420.0);
	}
	float skin = smoothstep(0.0, 0.1, ice * 1.25 - (1.0 - edge) - 0.12 * vn2(wp.xz * 5.0));
	vec3 frost = mix(vec3(0.09, 0.17, 0.25), vec3(0.3, 0.41, 0.53), vn2(wp.xz * 2.1) * 0.6 + 0.4 * vn2(wp.xz * vec2(11.0, 7.0)));
	c = mix(c, mix(frost, c, 0.25), skin * 0.9);
	c += lamp * l * (0.25 + f) * 1.3 * (1.0 - 0.85 * skin);
	ALBEDO = c;
}
