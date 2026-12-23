// The lamp in the Borehole's shaft (shaft.gd). Everything down there is lit by this sum alone, no real
// light: the round beam of the lamp, the little that leaks through its cage, daylight from the top and,
// at the end, the warmth that comes up. All places are in the shaft's own metres (y up, 0 at the collar).
uniform mat4 shaft_from_world;
uniform vec3 lamp = vec3(0.0);
uniform vec3 aim = vec3(0.0, 0.0, -1.0);
uniform vec3 eye = vec3(0.0);
uniform float lamp_k = 1.0;
uniform float warm = 0.0;      // the warmth from below, 0 to 1
uniform float warm_top = -200.0; // and how high it has come

const vec3 LAMP_COL = vec3(1.0, 0.74, 0.42);
const vec3 HEART_COL = vec3(1.0, 0.42, 0.14);

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

// col: the surface's colour. icy: 0 to 1, light spreads inside it and it shines.
vec3 lamp_lit(vec3 col, vec3 p, vec3 n, float icy, float gloss) {
	vec3 d = lamp - p;
	float r = length(d);
	d /= r;
	float c = dot(-d, aim);
	float beam = smoothstep(0.90, 0.972, c);
	beam *= 0.8 + 0.2 * smoothstep(0.972, 0.995, c);
	float nl = max(dot(n, d), 0.0) * 0.7 + 0.3;
	float leak = 0.40 / (0.8 + r * r * 0.11);
	vec3 lit = col * LAMP_COL * nl * (beam * 1.75 / (1.0 + r * r * 0.018) + leak) * lamp_k;
	// Inside ice the light runs on, bluer the further it gets.
	lit += col * vec3(0.12, 0.42, 0.60) * icy * (smoothstep(0.55, 0.97, c) * 0.42 + leak * 0.45) * lamp_k;
	// Never quite black: snow lets a little blue through a long way down.
	lit += col * vec3(0.045, 0.062, 0.082) * (0.6 + 0.4 * n.y);
	vec3 v = normalize(eye - p);
	float s = pow(max(dot(n, normalize(d + v)), 0.0), mix(18.0, 90.0, gloss));
	lit += LAMP_COL * s * gloss * (beam * 1.1 + leak * 0.8) * lamp_k;
	// Daylight down the hole.
	lit += col * vec3(0.30, 0.46, 0.66) * exp(p.y * 0.17) * (0.35 + 0.65 * max(n.y, 0.0)) * 0.55;
	// The warmth, from below.
	float up = smoothstep(warm_top + 5.0, warm_top - 9.0, p.y);
	lit += col * HEART_COL * warm * up * (0.45 + 0.55 * max(-n.y, 0.0) + 0.2 * nl) * (1.1 + 1.6 * exp((-86.0 - p.y) * 0.05));
	return lit;
}
