shader_type spatial;
// The big gauge of the cupola (cast_props.gd). band = 0: the enamel face with its marks; band = 1: the
// painted arc the needle has to stay in, `lo`..`hi` (0..1 of the scale), over the face.
// 0 stands at lower left, 1 at lower right, as on a steam gauge.
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://planet/planets/anvil/cast_lib.gdshaderinc"

uniform float band = 0.0;
uniform float lo = 0.45;
uniform float hi = 0.65;
uniform float inside = 0.0;          // 1 = the needle is in the band: the paint looks fresher
uniform vec3 face : source_color = vec3(0.8, 0.76, 0.66);
uniform vec3 good : source_color = vec3(0.13, 0.42, 0.2);

const float SWEEP = 2.18;            // rad either side of straight up (cast_fire_props.gd DIAL_SWEEP)

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	float r = length(lp.xy);
	float v = (atan(lp.x, lp.y) + SWEEP) / (2.0 * SWEEP);
	float dirt = fbm(lp.xy * 5.0 + 3.0);
	if (band > 0.5) {
		float e = min(fwidth(v) * 0.8, 0.01);   // v jumps straight below the middle
		if (v < lo - e || v > hi + e) {
			discard;
		}
		float n = vn(lp.xy * 40.0);
		ALBEDO = good * (0.8 + 0.3 * n) * (0.85 + 0.35 * inside);
		ROUGHNESS = 0.45;
		EMISSION = good * (0.2 + 0.15 * inside);
	} else {
		float R = 0.86;
		float on = step(0.0, v) * step(v, 1.0);
		float tick = abs(fract(v * 10.0 + 0.5) - 0.5) / 10.0 * 2.0 * SWEEP * r;
		float fine = abs(fract(v * 50.0 + 0.5) - 0.5) / 50.0 * 2.0 * SWEEP * r;
		float px = fwidth(r);
		float ink = (1.0 - smoothstep(0.011, 0.011 + px, tick)) * smoothstep(0.63, 0.63 + px, r);
		ink = max(ink, (1.0 - smoothstep(0.004, 0.004 + px, fine)) * smoothstep(0.72, 0.72 + px, r));
		ink *= on * (1.0 - smoothstep(0.79, 0.79 + px, r));
		ink = max(ink, (1.0 - smoothstep(0.006, 0.006 + px, abs(r - 0.8))) * step(-0.004, v) * step(v, 1.004));
		vec3 c = face * (0.86 + 0.2 * dirt);
		c = mix(c, c * vec3(0.55, 0.42, 0.28), smoothstep(0.62, R, r + (dirt - 0.5) * 0.35) * 0.6);
		// The far end is painted red: too hot.
		float over = smoothstep(0.885, 0.89, v) * on * step(0.7, r) * step(r, 0.79);
		c = mix(c, vec3(0.5, 0.07, 0.04), over * 0.85);
		ALBEDO = mix(c, vec3(0.03), ink * 0.92);
		ROUGHNESS = 0.3 + 0.3 * dirt;
		// A small lamp behind the enamel, so that it can be read at night.
		EMISSION = c * vec3(1.0, 0.86, 0.66) * 0.2 * (1.0 - 0.95 * ink) * (1.0 - 0.6 * r * r);
	}
	SPECULAR = 0.45;
}
