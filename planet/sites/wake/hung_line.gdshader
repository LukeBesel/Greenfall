shader_type spatial;
// A rope with things pegged to it (planet/sites/wake/act_bunting.gd), bent in the vertex shader: the
// rope is a true catenary between its two ends, the cloth follows it and moves in the wind from TIME,
// so a line that hangs costs no script. Model space: the rope's upper end at 0, x level along it, y up.
// CUSTOM0 = metres back from the rope's far end, seed, unused, stuff (0 cloth, 1 rope, 2 wood, 3 tin);
// CUSTOM1 = a patch's middle and half size (UV); CUSTOM2 = second colour, pattern; CUSTOM3 = patch
// colour. VERTEX = offset from the rope's point: x along it, y up, z out.
render_mode cull_disabled, depth_draw_opaque;

uniform float paid = 10.0;    // metres of rope that are out
uniform float scale_a = 20.0; // the catenary's scale and lowest point
uniform float low_x = 5.0;
uniform float drop = 1.0;     // how far its belly hangs under the straight line
uniform float dx = 10.0;
uniform float end_y = -5.0;
uniform float stir = 0.0;     // 1 while it runs out
uniform float wind = 1.0;
uniform float phase = 0.0;

varying flat vec4 v_c0;
varying flat vec4 v_c1;
varying flat vec4 v_c2;
varying flat vec4 v_c3;
varying vec2 v_m;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x), mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

float gust(float t) {
	return 0.55 + 0.3 * sin(t * 0.43 + phase) + 0.15 * sin(t * 1.07 + phase * 2.3);
}

vec3 rope(float s) {
	s = clamp(s, 0.0, paid);
	float x = low_x + scale_a * asinh(s / scale_a + sinh(-low_x / scale_a));
	float y = scale_a * (cosh((x - low_x) / scale_a) - cosh(low_x / scale_a));
	float belly = max(0.0, end_y * x / max(dx, 0.05) - y);
	float t = TIME;
	float z = belly * (0.13 * wind * gust(t * 0.8) + 0.05 * sin(t * 1.25 + phase) + 0.1 * stir * sin(t * 3.1 + phase))
		+ min(belly, 0.5) * 0.06 * sin(s * 1.3 - t * 2.6 + phase);
	return vec3(x, y, z);
}

vec3 place(vec3 v, float from_end, float seed, float stuff, float open) {
	float s = paid - from_end;
	if (stuff > 0.5 && stuff < 2.5) {  // rope and pegs: a section square to the rope
		vec3 c = rope(s + (stuff > 1.5 ? v.x : 0.0));
		vec3 d = normalize(rope(s + 0.05) - rope(s - 0.05) + vec3(1e-5, 0.0, 0.0));
		vec3 up = normalize(vec3(-d.y, d.x, 0.0));
		return c + (up * v.y + vec3(0.0, 0.0, v.z)) * open;
	}
	vec3 c = rope(s + v.x * open);
	vec3 d = normalize(rope(s + 0.05) - rope(s - 0.05) + vec3(1e-5, 0.0, 0.0));
	float hang = -v.y * mix(0.15, 1.0, open);
	float t = TIME;
	float g = gust(t + s * 0.11);
	float lean = wind * (0.16 + 0.3 * g) * (stuff > 2.5 ? 0.6 : 1.0) + 0.75 * stir * sin(t * 4.3 + s * 0.9 + seed);
	// Pegged cloth hangs plumb but leans a little with a steep rope.
	vec3 down = normalize(mix(vec3(0.0, -1.0, 0.0), normalize(vec3(d.y, -d.x, 0.0)), 0.4));
	vec3 p = c + down * hang * cos(lean) + vec3(0.0, 0.0, hang * sin(lean) + v.z);
	if (stuff > 2.5) {  // a ribbon of tin turns about itself
		float a = hang * 2.6 + sin(t * 1.7 + seed) * 0.9 * wind + stir * t * 5.0;
		a *= smoothstep(0.02, 0.25, hang);
		p += vec3(v.x * open * (cos(a) - 1.0), 0.0, v.x * open * sin(a));
	} else {
		float rip = hang * (0.075 * wind * (0.5 + g) + 0.2 * stir);
		p.z += rip * sin(v.x * 3.2 * sign(sin(seed * 7.0)) + hang * 5.2 - t * (3.6 + 3.5 * stir) + seed);
		p.z += rip * 0.45 * sin(v.x * 7.0 - hang * 3.0 + t * 5.3 + seed * 2.0);
		p.x += rip * 0.35 * sin(t * 2.2 + seed);
	}
	return p;
}

void vertex() {
	v_c0 = CUSTOM0;
	v_c1 = CUSTOM1;
	v_c2 = CUSTOM2;
	v_c3 = CUSTOM3;
	v_m = VERTEX.xy;
	float out_s = paid - CUSTOM0.x;
	float open = CUSTOM0.w > 0.5 && CUSTOM0.w < 1.5 ? step(-0.0001, out_s) : smoothstep(0.0, 1.5, out_s);
	vec3 p = place(VERTEX, CUSTOM0.x, CUSTOM0.y, CUSTOM0.w, open);
	vec3 px = place(VERTEX + vec3(0.03, 0.0, 0.0), CUSTOM0.x - (CUSTOM0.w > 0.5 && CUSTOM0.w < 1.5 ? 0.03 : 0.0), CUSTOM0.y, CUSTOM0.w, open) - p;
	vec3 py = place(VERTEX + vec3(0.0, 0.03, 0.0), CUSTOM0.x, CUSTOM0.y, CUSTOM0.w, open) - p;
	vec3 tx = normalize(px + vec3(1e-5, 0.0, 0.0));
	vec3 tz = normalize(cross(tx, py + vec3(0.0, 1e-5, 0.0)));
	vec3 ty = cross(tz, tx);
	NORMAL = normalize(tx * NORMAL.x + ty * NORMAL.y + tz * NORMAL.z);
	VERTEX = p;
}

// Running stitches along the inside of a rectangle: d = distance in from its edge, run = metres along it.
float stitch(float d, float run) {
	return smoothstep(0.007, 0.003, abs(d - 0.02)) * step(0.35, fract(run * 22.0));
}

void fragment() {
	vec3 dye = COLOR.rgb;
	vec2 uv = UV;
	float stuff = v_c0.w;
	int pat = int(v_c2.w + 0.5);
	vec3 two = v_c2.rgb;
	// Stitches and weave are for near by; far off they would only sparkle.
	float near = 1.0 - smoothstep(0.004, 0.011, fwidth(v_m.x) + fwidth(v_m.y));
	float grain = noise(v_m * 9.0 + v_c0.y * 17.0);
	float rough = 0.92;
	float metal = 0.0;
	if (stuff < 0.5) {
		float k = 0.0;
		vec2 c = abs(uv - 0.5);
		if (pat == 1) k = max(step(c.x, 0.11), step(c.y, 0.11));
		else if (pat == 2) k = mod(step(0.5, uv.x) + step(0.5, uv.y), 2.0);
		else if (pat == 3) k = step(0.5, uv.x);
		else if (pat == 4) k = step(max(c.x, c.y), 0.2);
		else if (pat == 5) k = step(min(abs(uv.x - uv.y), abs(1.0 - uv.x - uv.y)), 0.13);
		else if (pat == 6) k = step(0.5, fract(v_m.y * 9.0));
		else if (pat == 7) k = 1.0 - step(max(c.x, c.y), 0.32);
		else if (pat == 8) k = 0.75 * max(step(abs(uv.y - 0.3), 0.035), max(step(abs(uv.y - 0.72), 0.035), step(abs(length((uv - 0.51) * vec2(1.0, 1.15)) - 0.13), 0.025)));
		else if (pat == 9) k = 0.5 * (step(0.5, fract(v_m.x * 8.0)) + step(0.5, fract(v_m.y * 8.0)));
		else if (pat == 10) k = step(c.x, 0.013) + step(length(vec2(c.x, fract(v_m.y * 9.0) / 9.0 - 0.055) * vec2(1.0, 1.0)), 0.02);
		dye = mix(dye, two, clamp(k, 0.0, 1.0) * (0.86 + 0.14 * grain));
		// The hem, and a patch sewn on.
		float side = min(uv.x, 1.0 - uv.x);
		dye *= 1.0 - 0.16 * smoothstep(0.05, 0.03, min(side, 1.0 - uv.y));
		if (v_c1.z > 0.001) {
			vec2 q = abs(uv - v_c1.xy + vec2(0.05, -0.05) * (uv.yx - v_c1.yx)) - v_c1.zw;
			float in_d = -max(q.x, q.y) * 0.7;
			if (in_d > 0.0) {
				dye = mix(v_c3.rgb, v_c3.rgb * 0.82, step(0.5, fract((v_m.x + v_m.y) * 14.0)) * step(0.5, v_c3.a));
				dye = mix(dye, vec3(0.86, 0.82, 0.72), near * stitch(in_d, q.x > q.y ? v_m.y : v_m.x));
			} else if (in_d > -0.015) {
				dye *= 0.7;
			}
		}
		dye = mix(dye, vec3(0.76, 0.73, 0.67), 0.13);  // washed often
		// Weave, sun-fade in blots, grime toward the lower edge.
		dye *= 0.95 + 0.05 * near * near * sin(v_m.x * 380.0) * sin(v_m.y * 380.0);
		dye = mix(dye, vec3(dot(dye, vec3(0.33))) * 1.12, 0.1 + 0.22 * grain);
		dye *= 1.0 - 0.25 * smoothstep(0.55, 1.0, uv.y) * noise(v_m * 5.0 + v_c0.y);
	} else if (stuff < 1.5) {
		dye *= 0.78 + 0.22 * step(0.5, fract(v_c0.x * 0.0 + uv.x * 14.0 + uv.y * 2.0));
	} else if (stuff > 2.5) {
		float rust = smoothstep(0.52, 0.75, noise(v_m * 11.0 + v_c0.y * 5.0) + 0.12 * step(0.94, uv.y));
		float label = step(0.12, uv.x) * step(uv.x, 0.88) * step(0.5, v_c1.x);
		dye = mix(dye, two, label * (0.75 + 0.25 * grain));
		dye = mix(dye, vec3(0.42, 0.24, 0.14), rust);
		rough = mix(0.34, 0.85, max(rust, label * 0.4));
		metal = (1.0 - rust) * mix(0.75, 0.15, label);
	}
	vec3 alb = pow(clamp(dye, 0.0, 1.0), vec3(2.2));
	ALBEDO = alb;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.35;
	if (stuff < 0.5) {
		BACKLIGHT = alb * 0.8;
	}
}
