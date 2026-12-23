shader_type canvas_item;
// The harbour office's table under the chart (lost_chart.gd): dark oiled boards in lamp light, with
// the sheet's soft shadow on them.

uniform vec2 px = vec2(1280.0, 720.0);
uniform float k = 1.0;
uniform vec4 sheet = vec4(100.0, 10.0, 900.0, 660.0); // position and size of the paper, in pixels

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.1 + 5.0) * 0.28 + noise(p * 4.3 + 1.0) * 0.17;
}

float box_far(vec2 p, vec2 at, vec2 size) {
	vec2 q = abs(p - at - size * 0.5) - size * 0.5;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
}

void fragment() {
	vec2 at = UV * px;
	vec2 p = (at - px * 0.5) / k + vec2(4000.0, 330.0);
	const float BOARD = 148.0;
	float row = floor(p.y / BOARD);
	float in_y = fract(p.y / BOARD) * BOARD;
	vec2 g = p + vec2(hash(vec2(row, 3.0)) * 900.0, row * 57.0);
	// Growth rings cut lengthwise: long lines that bend slowly.
	float bend = fbm(g * vec2(0.0028, 0.012)) * 46.0 + fbm(g * vec2(0.011, 0.03)) * 7.0;
	float rings = 0.5 + 0.5 * sin((g.y + bend * 2.2) * 0.42);
	float fine = noise(g * vec2(0.018, 1.15)) * 0.6 + noise(g * vec2(0.05, 2.3)) * 0.4;
	float pores = smoothstep(0.70, 0.95, noise(g * vec2(0.045, 1.9) + 31.0));
	vec3 col = mix(vec3(0.150, 0.080, 0.043), vec3(0.285, 0.165, 0.090), rings * 0.42 + fine * 0.5);
	col *= 0.82 + 0.30 * hash(vec2(row, 11.0));
	col *= 1.0 - 0.38 * pores;
	col *= 0.86 + 0.28 * fbm(g * 0.008);
	// The joint between two boards: a dark gap with a worn, lighter edge.
	float gap = min(in_y, BOARD - in_y);
	col *= mix(0.22, 1.0, smoothstep(0.4, 2.2, gap));
	col += vec3(0.05, 0.032, 0.018) * exp(-(gap - 3.2) * (gap - 3.2) * 0.45);
	// Lamp light from the upper left, dying away towards the corners.
	vec2 l = (at - px * vec2(0.36, 0.24)) / px.y;
	float lamp = exp(-dot(l, l) * 0.95);
	col *= 0.34 + 1.05 * lamp;
	col += vec3(0.075, 0.052, 0.030) * lamp * lamp * (0.5 + 0.5 * fine);
	// The sheet's shadow: tight where it touches, wide where it lifts.
	float d = box_far(at - vec2(3.0, 5.0) * k, sheet.xy, sheet.zw) / k;
	col *= 1.0 - 0.62 * exp(-max(d, 0.0) * 0.17) - 0.24 * exp(-max(d, 0.0) * 0.045);
	COLOR = vec4(col, COLOR.a);
}
