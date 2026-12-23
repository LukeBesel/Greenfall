shader_type spatial;
// The cook's chalk board (soup.gd): slate gone grey from years of wiping, and one place at the bottom where
// a sleeve went through the last line.
render_mode diffuse_burley, specular_disabled;

uniform vec2 smudge = vec2(0.85, 0.715);
uniform vec2 smudge_size = vec2(0.16, 0.05);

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

void fragment() {
	float wipe = noise(UV * vec2(3.0, 1.6) + noise(UV * 4.0)) * 0.6 + noise(UV * vec2(26.0, 5.0)) * 0.4;
	vec3 col = mix(vec3(0.028, 0.04, 0.037), vec3(0.075, 0.092, 0.088), wipe);
	vec2 q = (UV - smudge) / smudge_size;
	q.y += q.x * 0.25;
	float streak = noise(vec2(UV.x * 7.0, (UV.y + UV.x * 0.05) * 90.0));
	float smear = (1.0 - smoothstep(0.35, 1.0, length(q * vec2(1.0, 0.8)))) * (0.35 + 0.65 * streak);
	col = mix(col, vec3(0.56, 0.58, 0.56), smear * 0.8);
	ALBEDO = col;
	ROUGHNESS = 0.95;
}
