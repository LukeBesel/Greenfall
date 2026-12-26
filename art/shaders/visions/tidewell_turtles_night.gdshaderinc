// The night over Tidewell's oldest beach ("The small turtles"): stars, thin clouds and the moon called
// Lantern, with one thick cloud that lets it go. The dome draws it, the sea and the wet sand mirror it
// with the same function, and the shape of the beach and of its waves is here for all who need it.
// story/visions/tidewell_turtles.gd has the same shore() and swash() for what walks and floats.
uniform float now = 0.0;
uniform float moon = 1.0;                       // how much of the moonlight comes through, 0..1
uniform vec3 moon_dir = vec3(0.12, 0.155, -1.0);
uniform vec3 zenith : source_color = vec3(0.07, 0.11, 0.23);
uniform vec3 low : source_color = vec3(0.25, 0.35, 0.46);
uniform vec3 moon_col : source_color = vec3(0.93, 0.95, 0.94);
uniform float reach[5];                         // how high each wave runs up, metres

float star(vec3 d, float scale, float density, float size) {
	vec3 p = d * scale;
	vec3 i = floor(p);
	float h = vh31(i);
	if (h < 1.0 - density) {
		return 0.0;
	}
	vec3 s = vec3(vh31(i + 1.3), vh31(i + 12.7), vh31(i + 24.1)) * 0.5 + 0.25;
	float b = (h - 1.0 + density) / density;
	float r = length(fract(p) - s) / (size * (0.6 + 0.6 * b));
	return max(1.0 - r, 0.0) * (0.25 + 2.0 * b * b * b);
}

// sharp: 1 the sky itself, 0 as rippled water shows it (no stars, a softer moon).
vec3 night(vec3 d, float sharp) {
	float el = max(d.y, 0.0);
	vec3 c = mix(zenith, low, exp(-el * 5.5));
	vec3 m = normalize(moon_dir);
	float a = max(dot(d, m), 0.0);
	float shine = 0.3 + 0.7 * moon;
	c += moon_col * (pow(a, 30.0) * 0.07 + pow(a, 260.0) * 0.2) * shine;
	// Thin clouds everywhere, and the thick one, which slides off to the left.
	vec2 q = d.xz / (el + 0.14);
	float n = vfbm(q * vec2(0.5, 1.2) + vec2(now * 0.01, 0.0));
	float thin = smoothstep(0.5, 0.78, n) * smoothstep(0.02, 0.12, el) * 0.45;
	float az = atan(d.x, -d.z) - atan(m.x, -m.z) + (now - 4.5) * 0.036;
	float up = el - m.y;
	float thick = smoothstep(0.24, 0.62, exp(-az * az / 0.03 - up * up / 0.0026) * (0.6 + 0.8 * n));
	vec3 lit = mix(low * 0.62, moon_col * 0.5, pow(a, 90.0) * shine * 0.75);
	c = mix(c, lit, max(thin, thick * 0.92));
	float clear_ = (1.0 - thin) * (1.0 - thick);
	if (sharp > 0.5) {
		float disc = smoothstep(cos(0.0245), cos(0.0225), a);
		float seas = 0.72 + 0.4 * vn3(d * 85.0);
		c = mix(c, moon_col * seas * 1.5 * shine, disc * (1.0 - thick * 0.95));
		float high = smoothstep(0.03, 0.22, el) * clear_ * (1.0 - disc);
		float s = star(d, 62.0, 0.1, 0.17) + star(d.yzx, 150.0, 0.14, 0.24) * 0.3 + star(d.zxy, 105.0, 0.08, 0.21) * 0.5;
		c += vec3(0.85, 0.92, 1.0) * s * high * 0.8;
	}
	return c;
}

// The moon's long path towards the eye. v looks at the water, g is the slope of its ripples there.
float moon_path(vec3 v, vec2 g, float wide) {
	vec3 m = normalize(moon_dir);
	float fv = max(length(v.xz), 0.001);
	float fm = length(m.xz);
	float side = (v.x * m.z - v.z * m.x) / (fv * fm) + g.x * 0.12;
	float dip = v.y / fv + m.y / fm + g.y * 0.1;
	return exp(-side * side / (wide * wide) - dip * dip * 14.0) * moon;
}

float shore(vec2 p) {
	return 0.085 * (p.y + 2.8) + 0.018 * sin(p.x * 0.9 + 0.6) + 0.01 * sin(p.x * 2.3 + p.y * 0.8);
}

// The same with the hollow they climb out of.
float lay(vec2 p) {
	float r = length((p - vec2(0.12, 0.2)) * vec2(1.0, 1.25)) / 0.2;
	return shore(p) - 0.045 * exp(-r * r * 1.4) + 0.016 * exp(-(r - 1.35) * (r - 1.35) * 9.0);
}

// Which wave it is at this place on the beach, and how far it has come (0..1).
vec2 beat(float x) {
	float q = (now - 0.9) / 5.0 + 0.03 * sin(x * 0.5) + 0.018 * sin(x * 1.3 + 1.0);
	return vec2(floor(q), fract(q));
}

float swash(float x) {
	vec2 b = beat(x);
	return reach[int(clamp(b.x + 1.0, 0.0, 4.0))] * smoothstep(0.0, 0.3, b.y) * (1.0 - smoothstep(0.34, 1.0, b.y)) - 0.02;
}

// The next wave on its way in: where its crest is, and how far it has come (0..1).
vec2 crest(float x) {
	vec2 b = beat(x);
	float q = b.x + b.y + 0.9;
	float u = fract(q);
	return vec2(mix(-15.0, -2.9, u) + 0.35 * sin(x * 0.45 + floor(q)), u);
}
