shader_type spatial;
// The reef awake (story/visions/tidewell_reef.gd): every solid thing under the water, the corals,
// the rock they grow on, the fish and the ray. A soft light spreads out from one place (`from`), a
// ball `front` metres wide, and breathes slowly wherever it has been. All set by `now`.
//   COLOR.r how far it sways   COLOR.g occlusion   COLOR.b living tips   COLOR.a pale skin
//   UV = (round the stem, metres along it)   UV2.x = 1 for arms that fold shut in the dark
//   INSTANCE_CUSTOM = hue, a number of its own, strength of its light, skin colour
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/vision_noise.gdshaderinc"

uniform int kind = 0;            // 0 stems, 1 brain coral, 2 rock and sand, 3 fish, 4 the ray
uniform float now = 0.0;
uniform vec3 from = vec3(0.0);
uniform float front = 0.0;
uniform vec3 ray_at = vec3(0.0);
uniform float gain = 1.0;
uniform float net_gain = 0.45;
uniform float sway = 0.05;
uniform float dots = 5.0;        // polyps round a stem
uniform float ribs = 0.0;        // above 0: ribs along it instead
uniform float half_span = 2.3;
uniform vec3 teal : source_color = vec3(0.05, 0.86, 0.72);
uniform vec3 violet : source_color = vec3(0.5, 0.2, 1.0);
uniform vec3 amber : source_color = vec3(1.0, 0.6, 0.16);

varying vec3 op;
varying vec3 wp;
varying float up;
varying float lit;
varying vec3 light_c;
varying vec3 skin;

vec3 hue(float h) {
	return h < 0.5 ? mix(teal, violet, smoothstep(0.2, 0.5, h)) : mix(violet, amber, smoothstep(0.55, 0.85, h));
}

float wake(vec3 p, float own) {
	float d = length((p - from) * vec3(1.0, 1.9, 1.0));
	float on = smoothstep(0.0, 8.0, front - d);
	float c = (front - d - 5.0) / 3.5;
	float crest = exp(-c * c);
	vec2 r = p.xz - ray_at.xz;
	float under = exp(-dot(r, r) / 14.0);
	return on * (0.7 + 0.2 * sin(now * 0.8 - d * 0.25 + own * 1.6)) + 0.3 * crest * on + 0.45 * under * on;
}

void vertex() {
	op = VERTEX;
	float own = INSTANCE_CUSTOM.y;
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	if (kind == 4) {
		float s = abs(VERTEX.x) / half_span;
		float ph = now * 1.2 - s * 1.0;
		VERTEX.y += (sin(ph) * 0.62 + 0.12) * pow(s, 1.7) * half_span * 0.62;
		float slope = (sin(ph) * 0.62 + 0.12) * 1.05 * pow(s, 0.7) * sign(VERTEX.x);
		NORMAL = normalize(vec3(NORMAL.x - slope * NORMAL.y, NORMAL.y + slope * NORMAL.x, NORMAL.z));
		VERTEX.x *= 1.0 - 0.1 * s * abs(sin(ph));
		VERTEX.x += sin(now * 0.7 + VERTEX.z) * 0.08 * smoothstep(-1.0, -4.0, VERTEX.z);
		lit = 1.0;
		light_c = teal;
		skin = vec3(0.05, 0.08, 0.13);
	} else if (kind == 3) {
		VERTEX.x += sin(now * 7.0 + own * 6.28 + VERTEX.z * 9.0) * 0.022 * smoothstep(0.1, -0.24, VERTEX.z);
		lit = smoothstep(0.0, 1.0, INSTANCE_CUSTOM.z);
		light_c = hue(INSTANCE_CUSTOM.x);
		skin = mix(vec3(0.2, 0.36, 0.5), vec3(0.5, 0.34, 0.2), INSTANCE_CUSTOM.w);
	} else {
		lit = wake(kind == 2 ? (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz : mix(o, (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, 0.7), own);
		if (UV2.x > 0.5) {
			float open = clamp(lit * 1.3, 0.0, 1.0);
			VERTEX.xz *= mix(0.42, 1.0, open);
			VERTEX.y *= mix(0.8, 1.0, open);
		}
		vec2 w = vec2(sin(now * 0.9 + o.x * 0.5 + op.y * 1.3 + op.x * 1.7), cos(now * 0.73 + o.z * 0.5 + op.y * 1.1 + op.z * 1.9));
		VERTEX.xz += w * sway * COLOR.r;
		light_c = hue(INSTANCE_CUSTOM.x);
		lit *= INSTANCE_CUSTOM.z;
		skin = mix(mix(vec3(0.42, 0.2, 0.17), vec3(0.16, 0.3, 0.28), smoothstep(0.0, 0.5, INSTANCE_CUSTOM.w)), vec3(0.32, 0.2, 0.38), smoothstep(0.5, 1.0, INSTANCE_CUSTOM.w)) * 0.75;
	}
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
	if (kind == 2) {
		float n = vn2(wp.xz * 0.16 + 3.0);
		light_c = hue(smoothstep(0.25, 0.8, n) * 0.8);
	}
}

// The maze of ridges on a brain coral. xyz its slope, w its height.
vec4 maze(vec3 p) {
	vec3 s = sin(p);
	vec3 c = cos(p);
	return vec4(c * c.yzx - s.zxy * s, dot(s, c.yzx));
}

void fragment() {
	vec3 n = dot(NORMAL, NORMAL) > 0.0001 ? normalize(NORMAL) : VIEW;
	float face = clamp(abs(dot(n, VIEW)), 0.0, 1.0);
	if (dot(n, VIEW) < 0.0) {
		n = -n;
	}
	float edge = (1.0 - face) * (1.0 - face);
	vec3 c = skin;
	float g;
	if (kind == 0) {
		vec2 q = vec2(UV.x * dots, UV.y * 13.0);
		q.x += 0.5 * mod(floor(q.y), 2.0);
		float r = length(fract(q) - 0.5);
		float far = smoothstep(0.35, 0.9, fwidth(q.y));
		float polyp = mix(smoothstep(0.34, 0.12, r), 0.22, far);
		if (ribs > 0.5) {
			polyp = mix(0.3 * sin(UV.x * ribs * 6.28318) + 0.3 * vn3(op * 14.0), 0.15, smoothstep(0.12, 0.4, fwidth(UV.x * ribs)));
		}
		c = mix(c, c * 1.4 + 0.04, COLOR.b * 0.8) * (0.8 + 0.35 * polyp);
		g = 0.09 + polyp * 0.5 * (0.35 + 0.65 * COLOR.b) + COLOR.b * COLOR.b * 1.45 + edge * 0.35;
	} else if (kind == 1) {
		vec3 p = op * 26.0 + 2.6 * vec3(vn3(op * 3.0), vn3(op * 3.0 + 7.0), vn3(op * 3.0 + 13.0));
		vec4 m = maze(p);
		float far = smoothstep(0.7, 2.2, fwidth(p.x) + fwidth(p.y));
		float groove = mix(smoothstep(0.6, 0.0, abs(m.w)), 0.36, far);
		n = normalize(n + (VIEW_MATRIX * MODEL_MATRIX * vec4(m.xyz * sign(m.w), 0.0)).xyz * -0.22 * (1.0 - far));
		c *= 1.15 - 0.6 * groove;
		g = 0.08 + groove * 0.55 + edge * 0.25;
	} else if (kind == 2) {
		float a = vn2(wp.xz * 1.7 + wp.y);
		float b = vn3(wp * vec3(6.0, 6.0, 6.0) - vec3(0.0, 24000.0, 0.0));
		float sand = smoothstep(0.45, 0.62, COLOR.a + (a - 0.5) * 0.35) * smoothstep(0.5, 0.8, up);
		vec3 rock = mix(vec3(0.12, 0.13, 0.15), vec3(0.24, 0.15, 0.2), a) * (0.55 + 0.8 * b);
		vec3 q = vec3(wp.x, wp.y - 4000.0, wp.z);
		vec4 m = maze(q * 8.0 + 3.0 * vec3(a, b, a - b));
		n = normalize(n + (VIEW_MATRIX * vec4(m.xyz, 0.0)).xyz * 0.2 * (1.0 - 0.8 * sand) * (1.0 - smoothstep(6.0, 16.0, length(VERTEX))));
		rock *= 1.0 + 0.3 * m.w;
		float rip = sin(wp.z * 7.0 + 2.6 * a + wp.x * 1.2);
		c = mix(rock, vec3(0.17, 0.19, 0.21) * (0.85 + 0.07 * rip + 0.18 * b), sand);
		float spots = smoothstep(0.5, 0.85, b) * smoothstep(0.25, 0.7, a);
		g = mix(0.05 + spots * 1.3, 0.03, sand);
	} else if (kind == 3) {
		float dot3 = 0.35 + 0.65 * smoothstep(0.1, 0.9, sin(op.z * 80.0));
		float line = dot3 * smoothstep(0.02, 0.006, abs(op.y - 0.008)) * smoothstep(-0.12, -0.06, op.z) * smoothstep(0.14, 0.08, op.z);
		c = mix(c, vec3(0.45, 0.6, 0.65), COLOR.r);
		g = line * 1.6 + 0.05;
	} else {
		float s = abs(op.x) / half_span;
		float m = vn2(op.xz * 2.6 + 4.0);
		c = mix(skin * (0.7 + 0.7 * m), vec3(0.55, 0.62, 0.66) * (0.8 + 0.4 * m) * mix(1.0, 0.25, smoothstep(0.12, 0.85, s + 0.35 * (m - 0.5))) * mix(0.8, 1.0, smoothstep(0.0, 0.16, UV.y)), COLOR.a);
		// Points of light in a row along the wing's edge, and a few scattered on its back.
		vec2 q = vec2(op.x * 5.5, UV.y * 9.0);
		float r = length(fract(q) - 0.5);
		float keep = step(0.62, vh21(floor(q) + 3.0)) * (1.0 - COLOR.a);
		float row = smoothstep(0.3, 0.1, length(vec2(fract(op.x * 6.0) - 0.5, (UV.y - 0.9) * 5.0))) * smoothstep(0.95, 0.85, s);
		g = smoothstep(0.24, 0.08, r) * keep * 0.8 + row * 1.0 + edge * 0.1;
		c = c * mix(0.6, 1.0, COLOR.g);
		float gill = smoothstep(0.1, 0.02, abs(fract(UV.y * 17.0) - 0.5)) * step(0.3, UV.y) * step(UV.y, 0.58) * smoothstep(0.035, 0.02, abs(s - 0.13));
		c *= 1.0 - 0.6 * gill * COLOR.a;
		EMISSION = COLOR.a * mix(vec3(0.04, 0.2, 0.2), vec3(0.13, 0.1, 0.3), smoothstep(-1.0, 1.0, op.x)) * (0.75 - 0.6 * s);  // the reef's light from below
	}
	NORMAL = n;
	ALBEDO = c * mix(0.35, 1.0, COLOR.g);
	ROUGHNESS = kind == 4 ? 0.45 : 0.75;
	SPECULAR = 0.3;
	vec3 e = light_c * g * lit * gain;
	e += light_c * light_c * max(g * lit - 0.7, 0.0) * 0.35 + vec3(0.25) * max(g * lit - 1.1, 0.0);
	// The moon through the waves, faint.
	float net = up > 0.1 ? vcaustic(wp.xz * 0.7, now * 0.45 + 9.0) * up : 0.0;
	EMISSION += c * vec3(0.4, 0.8, 1.2) * (kind == 2 ? 0.0 : 0.14 + edge * 0.6) + e + ALBEDO * vec3(0.55, 0.85, 1.0) * net * net_gain * (kind == 3 ? 0.2 : 1.0);
}
