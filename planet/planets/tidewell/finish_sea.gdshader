shader_type spatial;
// [tw-finish] The finish set's sea, seen from above it. Out past the tide line it is clean: it mirrors the
// set's own sky, lets the sea bed through where it is shallow (the bed's height comes in as a picture, so
// no depth buffer is read and every renderer draws the same) and carries the lamps' long reflections. Before the
// line it is foul: a flat brown skin with scum and an oil film's dull colours. The line itself is a low
// wave with lace behind it.
render_mode unshaded, blend_mix, depth_draw_always, cull_back, shadows_disabled, fog_disabled;
#include "res://planet/planets/tidewell/finish_lib.gdshaderinc"

const int LAMPS = 14;
uniform sampler2D bed_tex : filter_linear, repeat_disable, hint_default_black;  // R: the bed, metres (sea level 0)
uniform vec4 bed_rect = vec4(-100.0, -200.0, 200.0, 230.0);       // x, z of its corner, size
uniform vec4 lamps[LAMPS];                                       // where, and how far it is on
uniform vec3 lamp_col[LAMPS];
uniform int lamp_n = 0;
uniform vec3 shallow : source_color = vec3(0.22, 0.80, 0.68);
uniform vec3 deep : source_color = vec3(0.0, 0.36, 0.44);
uniform float fine = 1.0;

varying vec3 wpos;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = distance(w.xz, CAMERA_POSITION_WORLD.xz);
	float near = 1.0 - smoothstep(50.0, 160.0, d);
	float b = line_d(w.xz);
	// The tide's own low wave, steeper on the side it runs to.
	float hump = b < 0.0 ? exp(-b * b * 0.35) : exp(-b * b * 0.035);
	w.y += swell(w.xz, clock) * near * mix(0.35, 1.0, smoothstep(-2.0, 6.0, b)) + hump * 0.34;
	wpos = w;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}

vec2 ripple(vec2 p, float dist) {
	vec2 g = vec2(0.055 * 0.21, 0.055 * 0.34) * cos(p.x * 0.21 + p.y * 0.34 + clock * 0.9)
		+ vec2(-0.04 * 0.43, 0.04 * 0.27) * cos(-p.x * 0.43 + p.y * 0.27 + clock * 1.13 + 1.7)
		+ vec2(0.028 * 0.11, -0.028 * 0.71) * cos(p.x * 0.11 - p.y * 0.71 + clock * 1.5 + 4.1);
	float k = 1.0 / (1.0 + dist * 0.012);
	g += dnoise(p * vec2(0.55, 0.9) + vec2(clock * 0.22, clock * 0.42)).yz * 0.05;
	g += dnoise(p * vec2(1.5, 2.3) + vec2(-clock * 0.35, clock * 0.55)).yz * 0.036 * k;
	g += dnoise(p * vec2(4.2, 5.6) + vec2(clock * 0.7, -clock * 0.5)).yz * 0.020 * k * fine;
	return g;
}

void fragment() {
	vec3 v = CAMERA_POSITION_WORLD - wpos;
	float dist = length(v);
	v /= dist;
	float b = line_d(wpos.xz);
	float clean = smoothstep(-0.6, 1.6, b);
	vec2 g = ripple(wpos.xz, dist) * mix(0.30, 1.0, clean);
	vec3 n = normalize(vec3(-g.x, 1.0, -g.y));
	vec3 r = reflect(-v, n);
	r.y = abs(r.y) + 0.012;
	r = normalize(r);
	float nv = max(dot(n, v), 0.0);
	float fres = 0.02 + 0.98 * pow(1.0 - nv, 5.0);
	fres *= mix(0.72, 1.0, exp(-dist * 0.01));  // far off the eye sees the sides of the waves
	vec3 mirror = sky_col(r, 0.0);
	float light = daylight();

	// Clean water.
	vec2 uv = (wpos.xz - bed_rect.xy) / bed_rect.zw;
	float bed = texture(bed_tex, clamp(uv, vec2(0.0), vec2(1.0))).r;
	if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) {
		bed = -18.0;
	}
	float depth = max(wpos.y - bed, 0.0);
	float through = exp(-depth * 0.21 / max(nv, 0.30));
	vec3 body = mix(shallow, deep, 1.0 - exp(-depth * 0.17)) * 0.46 * light;
	body *= 1.0 + 0.9 * (g.x + g.y);
	float a_clean = 1.0 - (1.0 - fres) * through;
	vec3 c_clean = (mirror * fres + body * (1.0 - fres) * (1.0 - through)) / max(a_clean, 0.02);
	float sp = max(dot(r, sun_dir), 0.0);
	float glit = mood.y * (pow(sp, 420.0) * 5.0 + pow(sp, 40.0) * 0.12);
	c_clean += vec3(1.0, 0.9, 0.7) * glit;
	// The lamps' roads across the water: each ripple that leans the right way carries a piece of them.
	for (int i = 0; i < lamp_n; i++) {
		if (lamps[i].w < 0.004) {
			continue;
		}
		vec3 to = lamps[i].xyz - wpos;
		float ld = length(to);
		to /= ld;
		vec3 e = r - to;
		float across = dot(e, normalize(vec3(to.z, 0.0, -to.x)));
		float along = dot(e, vec3(0.0, 1.0, 0.0));
		float road = exp(-across * across * 2600.0 - along * along * 70.0);
		c_clean += lamp_col[i] * lamps[i].w * road * 1.7;
	}
	// Lace behind the line, and a thin edge of it along the shore.
	float lace_n = abs(vnoise(wpos.xz * 1.7 + g * 9.0) - 0.5) * 2.0;
	float lace_f = abs(vnoise(wpos.xz * 4.6 - g * 5.0 + 9.0) - 0.5) * 2.0;
	float web = (1.0 - smoothstep(0.0, 0.30, lace_n)) * 0.75 + (1.0 - smoothstep(0.0, 0.34, lace_f)) * 0.5;
	float trail = exp(-max(b, 0.0) * 0.20) * step(-0.4, b);
	float crest = smoothstep(-0.8, 0.1, b) * (1.0 - smoothstep(0.5, 2.0, b));
	float foam = clamp(web * trail * 1.15 + crest * (0.55 + 0.6 * vnoise(wpos.xz * 3.0)), 0.0, 1.0);
	float edge = (1.0 - smoothstep(0.02, 0.22, depth + 0.07 * sin(clock * 0.8 + wpos.x * 0.6))) * clean;
	foam = max(foam, edge * (0.35 + 0.5 * web));

	// Foul water.
	float scum = smoothstep(0.52, 0.72, fbm(wpos.xz * vec2(0.13, 0.20) + vec2(clock * 0.01, 0.0)));
	float film = smoothstep(0.42, 0.66, fbm(wpos.xz * 0.21 + 20.0 + clock * 0.012));
	float bands = fbm(wpos.xz * 0.5 + 40.0) * 9.0 + nv * 5.0;
	vec3 oil = 0.5 + 0.5 * cos(bands + vec3(0.0, 2.1, 4.2));
	vec3 c_foul = vec3(0.062, 0.058, 0.044) + mirror * fres * 0.62;
	c_foul += oil * film * 0.045 * (0.35 + fres * 2.0);
	float crumb = vnoise(wpos.xz * 5.0) * 0.6 + vnoise(wpos.xz * 13.0) * 0.4;
	c_foul = mix(c_foul, vec3(0.170, 0.155, 0.112) * (0.55 + 0.8 * crumb), scum * smoothstep(0.30, 0.55, crumb) * 0.85);

	vec3 c = mix(c_foul, c_clean, clean);
	float a = mix(0.985, clamp(a_clean, 0.0, 1.0), clean);
	vec3 white = mix(vec3(0.42, 0.40, 0.34), vec3(0.93, 0.98, 0.97), clean) * (light * 0.92 + 0.05);
	c = mix(c, white, foam);
	a = max(a, foam);
	// Out at the skyline the sea goes into the air over it.
	float far = (1.0 - exp(-dist * mix(0.0016, 0.0042, mood.x)));
	c = mix(c, sky_col(normalize(vec3(-v.x, 0.012, -v.z)), 0.0), far * 0.92);
	ALBEDO = c;
	ALPHA = mix(a, 1.0, far);
}
