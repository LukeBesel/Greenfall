shader_type canvas_item;
// The old chart's sheet (lost_chart.gd, lost_chart_card.gd): warm laid paper, a few faint folds,
// age at the rim, and the thin wash a chart maker lays along the coast.

uniform vec2 px = vec2(900.0, 660.0);        // the sheet's size in pixels of the interface
uniform float k = 1.0;                       // drawing scale
uniform vec2 folds = vec2(3.0, 2.0);         // panels across and down; 1 = no fold
uniform vec4 chart = vec4(0.0, 0.0, 1.0, 1.0); // the printed square on the sheet, in UV
uniform sampler2D shore : filter_linear, repeat_disable, hint_default_black; // soft land mask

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
	return noise(p) * 0.5 + noise(p * 2.03 + 7.1) * 0.25 + noise(p * 4.1 + 3.7) * 0.15 + noise(p * 8.3) * 0.1;
}

// One crease: a worn light line, with the sheet falling away softly on both sides of it.
float crease(float d, float along) {
	float wear = 0.45 + 0.55 * noise(vec2(along * 0.035, 4.0));
	float line = exp(-d * d * 1.1) * 0.055 * wear - exp(-(d - 1.7) * (d - 1.7) * 0.7) * 0.075 * wear;
	return line + sign(d) * exp(-abs(d) * 0.03) * 0.022;
}

void fragment() {
	vec2 p = UV * px / k;
	vec2 size = px / k;
	float age = fbm(p * 0.006 + 2.0);
	vec3 col = mix(vec3(0.905, 0.835, 0.690), vec3(0.845, 0.752, 0.585), smoothstep(0.38, 0.72, age));
	col *= 0.975 + 0.05 * fbm(p * 0.045);
	// Fibres: long and short grain, very low.
	col *= 0.982 + 0.022 * noise(p * vec2(0.22, 1.7)) + 0.016 * hash(floor(p * 1.4));
	// Foxing: a few small round brown freckles, one at most in each patch of the sheet.
	vec2 patch_ = floor(p / 46.0);
	vec2 spot = (vec2(hash(patch_ + 3.0), hash(patch_ + 8.0)) * 0.6 + 0.2) * 46.0;
	float reach = 1.0 + 3.2 * hash(patch_ + 15.0);
	float fox = step(0.80, hash(patch_ + 21.0)) * smoothstep(reach, reach * 0.2, length(fract(p / 46.0) * 46.0 - spot) + noise(p * 0.5));
	col = mix(col, vec3(0.62, 0.44, 0.26), fox * 0.30);
	// The wash along the shore.
	vec2 m = (UV - chart.xy) / chart.zw;
	if (m.x > 0.0 && m.x < 1.0 && m.y > 0.0 && m.y < 1.0) {
		float s = texture(shore, m).r;
		float wash = smoothstep(0.02, 0.42, s) * (0.85 + 0.3 * age);
		col = mix(col, col * vec3(0.735, 0.875, 0.945), 0.24 + 0.72 * wash);
	}
	// Folds.
	float shade = 0.0;
	for (float i = 1.0; i < folds.x; i += 1.0) {
		float x = p.x - size.x * i / folds.x + (noise(vec2(p.y * 0.02, i * 9.0)) - 0.5) * 1.6;
		shade += crease(x, p.y) * (mod(i, 2.0) * 2.0 - 1.0 > 0.0 ? 1.0 : 0.8);
	}
	for (float j = 1.0; j < folds.y; j += 1.0) {
		float y = p.y - size.y * j / folds.y + (noise(vec2(p.x * 0.02, j * 5.0)) - 0.5) * 1.6;
		shade += crease(y, p.x + 300.0);
	}
	col *= 1.0 + shade;
	// The rim: handled for years, so a little darker, and not cut quite straight.
	vec2 e = min(p, size - p);
	float rim = min(e.x, e.y);
	float ragged = (fbm(p * 0.09) - 0.5) * 3.4 + 1.2;
	col *= mix(0.80, 1.0, smoothstep(-6.0, 34.0, rim + (age - 0.5) * 40.0));
	col *= mix(0.84, 1.0, smoothstep(0.0, 2.6, rim - ragged));
	// The lamp stands up on the left.
	col *= 1.045 - 0.13 * length((UV - vec2(0.28, 0.18)) * vec2(0.9, 0.8));
	COLOR = vec4(col, smoothstep(-0.6, 0.6, rim - ragged) * COLOR.a);
}
