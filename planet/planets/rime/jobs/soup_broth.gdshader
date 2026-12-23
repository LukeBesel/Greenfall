shader_type spatial;
// What stands in the Mess Hall's cauldron (soup.gd): broth seen from above, on a unit disc (radius 1 in
// local xz). boil 0..1: how many slow bubbles rise and burst; fat: golden eyes on it; stir turns it.
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 broth : source_color = vec3(0.8, 0.55, 0.25);
uniform vec3 deep : source_color = vec3(0.5, 0.28, 0.1);
uniform float boil = 0.5;
uniform float fat = 0.0;
uniform float stir = 0.0;
varying vec2 at;

float h(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}

// Round things in a grid, each with a life of its own: x = dome, y = rim.
vec2 rounds(vec2 p, float size, float speed, float share) {
	vec2 q = p * size;
	vec2 best = vec2(0.0);
	vec2 cell = floor(q);
	float seed = h(cell + 7.1);
	float t = TIME * speed + seed * 17.0;
	float n = floor(t);
	float life = fract(t);
	if (h(cell + n * 1.7) > share) return best;
	vec2 mid = cell + 0.5 + (vec2(h(cell + n), h(cell + n + 3.3)) - 0.5) * 0.36;
	float r = 0.3 * smoothstep(0.0, 0.5, life) * (0.6 + 0.4 * seed);
	float d = length(q - mid);
	float there = 1.0 - smoothstep(0.86, 0.95, life);
	best.x = (1.0 - smoothstep(r * 0.2, r, d)) * there;
	best.y = (1.0 - smoothstep(0.02, 0.07, abs(d - r))) * there;
	return best;
}

void vertex() {
	at = VERTEX.xz;
}

void fragment() {
	float r = length(at);
	float a = stir * (1.2 - r);
	vec2 p = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * at;
	float drift = noise(p * 3.0 + TIME * vec2(0.05, 0.08)) * 0.6 + noise(p * 9.0 - TIME * 0.06) * 0.4;
	vec3 col = mix(deep, broth, smoothstep(0.15, 0.75, drift));
	// Fat eyes: small bright rounds with a darker rim that wander slowly.
	vec2 q = p * 7.0 + vec2(TIME * 0.03, 0.0);
	vec2 cell = floor(q);
	float seed = h(cell);
	float eye = length(q - cell - 0.5 - (vec2(seed, h(cell + 5.0)) - 0.5) * 0.4) / (0.12 + seed * 0.2);
	float disc = 1.0 - smoothstep(0.85, 1.0, eye);
	col = mix(col, broth * 1.25 + vec3(0.1, 0.06, 0.0), disc * fat * 0.55);
	col *= 1.0 - fat * 0.3 * (1.0 - smoothstep(0.0, 0.16, abs(eye - 1.0)));
	vec2 big = rounds(p, 4.2, 0.55, boil * 0.6);
	vec2 small = rounds(p + 3.7, 9.0, 0.8, boil * 0.7);
	float dome = max(big.x, small.x * 0.7);
	float lip = max(big.y, small.y * 0.7);
	col = mix(col, broth * 1.15 + 0.08, dome * 0.5 + lip * 0.35);
	// Froth where it meets the iron.
	float froth = smoothstep(0.86, 0.99, r + (noise(p * 14.0) - 0.5) * 0.16) * boil;
	col = mix(col, broth * 0.7 + 0.3, froth * 0.65);
	col *= 1.0 - 0.45 * smoothstep(0.93, 1.0, r);
	ALBEDO = col;
	NORMAL_MAP = vec3(0.5 + (drift - 0.5) * 0.25 + (big.x - small.x) * 0.12, 0.5 + dome * 0.16, 1.0);
	ROUGHNESS = mix(0.22, 0.6, max(froth, dome * 0.5));
	SPECULAR = 0.45;
	EMISSION = col * 0.05;
}
