shader_type spatial;
// Ribbon Mill's last strip of steel, hung from the looping tower (machines_b_props.gd ribbon()).
// UV.x runs along it, UV.y across. It can hang, roll itself up, ripple, and be tied in a bow.
render_mode cull_disabled;
uniform float len = 19.0;
uniform float wide = 1.1;
uniform float down = 1.0;    // how much of it hangs; the rest is rolled up at its lower end
uniform float ripple = 0.12;
uniform float bow = 0.0;
varying float shade;

vec3 hang(float s) {
	float hung = min(s, down) * len;
	float t = hung / len;
	float wave = sin(hung * 0.75 - TIME * 2.1) * ripple * (0.3 + 3.2 * t);
	vec3 p = vec3(cos(hung * 0.4 - TIME * 1.3) * ripple * t * 1.6, -hung, wave);
	float over = max(s - down, 0.0) * len;
	float r = 0.32 + over * 0.012;
	float turn = over / 0.42;
	return p + vec3(0.0, -r * sin(turn), r - r * cos(turn)) * step(0.0001, over);
}

vec3 tied(float s) {
	vec3 knot = vec3(0.0, -len * 0.36, 0.5);
	if (s < 0.2) {
		float k = 1.0 - s / 0.2;
		return knot + vec3(-2.2 * k, -4.6 * k + sin(k * 5.0) * 0.3, 0.25 * k);
	}
	if (s > 0.8) {
		float k = (s - 0.8) / 0.2;
		return knot + vec3(2.2 * k, -4.6 * k + sin(k * 5.0) * 0.3, 0.45 * k);
	}
	float side = s < 0.5 ? 1.0 : -1.0;
	float a = (s < 0.5 ? s - 0.2 : s - 0.5) / 0.3 * TAU;
	return knot + vec3(side * 4.4 * sin(a * 0.5), 1.5 * sin(a) + 0.7 * sin(a * 0.5), 0.9 * sin(a * 0.5) * (0.6 + 0.4 * cos(a)));
}

vec3 path(float s) {
	return mix(hang(s), tied(s), bow);
}

void vertex() {
	float s = UV.x;
	vec3 p = path(s);
	vec3 along = normalize(path(min(s + 0.004, 1.0)) - path(max(s - 0.004, 0.0)) + vec3(0.0, -0.0001, 0.0));
	vec3 flat_in = normalize(vec3(-along.y, along.x, 0.0) + vec3(0.0001, 0.0, 0.0));
	vec3 across = normalize(mix(vec3(1.0, 0.0, 0.0), normalize(flat_in * 0.75 + vec3(0.0, 0.0, 0.65)), bow));
	across = normalize(across - along * dot(across, along));
	VERTEX = p + across * UV.y * wide;
	NORMAL = normalize(cross(across, along));
	shade = 0.5 + 0.5 * sin(s * 60.0);
}

void fragment() {
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ALBEDO = mix(vec3(0.7, 0.73, 0.76), vec3(0.9, 0.91, 0.92), shade);
	METALLIC = 0.3;
	ROUGHNESS = 0.32;
}
