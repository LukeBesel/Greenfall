// [tw-finish] What every material of Tidewell's finish set (finish_set.gd) shares: the hour (mood), the
// tide line, the one sky that the backdrop, the water's mirror and the haze all read, the water's own
// colour as seen from under it, and the light that dances on the sea bed. Metres; the sea is y = 0,
// -z is out to sea.

uniform vec3 mood = vec3(1.0, 0.0, 0.0);      // how much of it is murk / clean day / dusk (sums to 1)
uniform vec3 sun_dir = vec3(0.45, 0.78, 0.43); // toward the sun
uniform float front = -400.0;                  // the tide line's z: the sea is clean out past it, foul before it
uniform float clock = 0.0;                     // film seconds (everything that moves runs on it, so a pause holds it)
uniform float under = 0.0;                     // 1: the camera is under the surface
uniform float under_clean = 0.0;               // 0 silt and murk down there .. 1 clear
uniform vec2 wake_at = vec2(0.0, -30.0);       // where the reef wakes from
uniform float wake_r = 0.0;                    // how far its colour has come, metres

float h21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Value noise with its slope: x value, yz d/dp.
vec3 dnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	vec2 du = 6.0 * f * (1.0 - f);
	float a = h21(i);
	float b = h21(i + vec2(1.0, 0.0));
	float c = h21(i + vec2(0.0, 1.0));
	float d = h21(i + vec2(1.0, 1.0));
	float k = a - b - c + d;
	return vec3(a + (b - a) * u.x + (c - a) * u.y + k * u.x * u.y, du * (vec2(b - a, c - a) + k * u.yx));
}

float fbm(vec2 p) {
	return vnoise(p) * 0.52 + vnoise(p * 2.03 + 11.3) * 0.27 + vnoise(p * 4.1 + 5.7) * 0.14 + vnoise(p * 8.3 + 1.9) * 0.07;
}

float vnoise3(vec3 p) {
	float z = floor(p.z);
	float f = fract(p.z);
	f = f * f * (3.0 - 2.0 * f);
	return mix(vnoise(p.xy + z * vec2(37.0, 17.0)), vnoise(p.xy + (z + 1.0) * vec2(37.0, 17.0)), f);
}

// Metres behind the tide line (clean) or before it (negative: still foul). The line is not ruled.
float line_d(vec2 p) {
	return front - p.y + 7.0 * (vnoise(vec2(p.x * 0.055, 3.0)) - 0.5) + 2.2 * (vnoise(vec2(p.x * 0.23, clock * 0.25)) - 0.5) - 0.0012 * p.x * p.x;
}

// The slow swell. finish_set.gd _swell() has the same sums, for what floats on it.
float swell(vec2 p, float t) {
	return 0.055 * sin(p.x * 0.21 + p.y * 0.34 + t * 0.9) + 0.04 * sin(-p.x * 0.43 + p.y * 0.27 + t * 1.13 + 1.7)
		+ 0.028 * sin(p.x * 0.11 - p.y * 0.71 + t * 1.5 + 4.1) + 0.018 * sin(p.x * 0.93 + p.y * 0.62 + t * 1.9 + 2.3);
}

// The sky along d. detail 0 leaves out the clouds' small shapes (mirrored in the water, or as haze).
vec3 sky_col(vec3 d, float detail) {
	float y = max(d.y, 0.0);
	vec3 col = vec3(0.0);
	float az = dot(normalize(d.xz + vec2(1e-4)), normalize(sun_dir.xz + vec2(1e-4)));
	if (mood.x > 0.001) {  // a lid of smog: no sun in it, only a dull stain
		float m = 0.5;
		if (detail > 0.5) {
			vec2 q = d.xz / (y + 0.16);
			m = fbm(q * 0.8 + clock * 0.012);
		}
		vec3 c = mix(vec3(0.335, 0.315, 0.265), vec3(0.185, 0.182, 0.170), smoothstep(0.0, 0.5, y));
		c *= 0.72 + 0.56 * m;
		col += c * mood.x;
	}
	if (mood.y > 0.001) {
		vec3 c = mix(vec3(0.66, 0.84, 0.90), vec3(0.20, 0.50, 0.80), smoothstep(0.0, 0.28, y));
		c = mix(c, vec3(0.055, 0.22, 0.55), smoothstep(0.18, 0.95, y));
		float s = max(dot(d, sun_dir), 0.0);
		c += vec3(1.0, 0.86, 0.6) * (pow(s, 6.0) * 0.16 + pow(s, 60.0) * 0.35 + smoothstep(0.9993, 0.9997, s) * 7.0 * detail);
		vec2 q = d.xz / (y + 0.13) * 0.62 + vec2(clock * 0.006, 2.3);
		float n = detail > 0.5 ? fbm(q) : vnoise(q) * 0.6 + 0.2;
		float cover = smoothstep(0.50, 0.70, n) * smoothstep(0.015, 0.09, y);
		if (cover > 0.001) {
			float lit = detail > 0.5 ? clamp(0.62 + (n - fbm(q + normalize(sun_dir.xz) * 0.16)) * 3.4, 0.0, 1.0) : 0.7;
			vec3 cloud = mix(vec3(0.50, 0.61, 0.73), vec3(1.02, 0.98, 0.92), lit);
			c = mix(c, cloud, cover * 0.92);
		}
		col += c * mood.y;
	}
	if (mood.z > 0.001) {  // the sun has just gone: a warm band low down on its side, blue above
		float side = 0.5 + 0.5 * az;
		vec3 low = mix(vec3(0.12, 0.145, 0.24), vec3(0.92, 0.47, 0.20), pow(side, 2.4));
		vec3 mid = mix(vec3(0.05, 0.080, 0.18), vec3(0.30, 0.20, 0.27), pow(side, 1.6));
		vec3 c = mix(low, mid, smoothstep(0.0, 0.17, y));
		c = mix(c, vec3(0.022, 0.048, 0.125), smoothstep(0.10, 0.55, y));
		if (detail > 0.5) {
			vec2 q = vec2(atan(d.x, -d.z) * 2.6, y * 17.0);
			float n = fbm(q + vec2(clock * 0.004, 0.0));
			float cover = smoothstep(0.52, 0.74, n) * smoothstep(0.02, 0.07, y) * (1.0 - smoothstep(0.2, 0.42, y));
			c = mix(c, mix(vec3(0.10, 0.085, 0.17), vec3(0.95, 0.36, 0.22), pow(side, 2.0) * (1.0 - smoothstep(0.05, 0.36, y))), cover * 0.75);
			vec2 g = vec2(atan(d.x, d.z) * 38.0, d.y * 46.0);
			vec2 cell = floor(g);
			vec2 off = fract(g) - 0.5 - (vec2(h21(cell), h21(cell + 7.1)) - 0.5) * 0.7;
			float r = h21(cell + 3.3);
			c += vec3(0.8, 0.88, 1.0) * step(0.80, r) * smoothstep(0.09, 0.0, length(off)) * (r - 0.78) * 6.0 * smoothstep(0.16, 0.5, y) * (1.0 - cover);
		}
		col += c * mood.z;
	}
	return col;
}

// How light it is: what the water's own colour and foam are multiplied by.
float daylight() {
	return mood.x * 0.42 + mood.y * 1.0 + mood.z * 0.15;
}

// Looking through the water from inside it: the colour the distance goes to, along d.
vec3 water_col(vec3 d) {
	vec3 clear = mix(vec3(0.026, 0.330, 0.430), vec3(0.008, 0.125, 0.195), smoothstep(0.0, -0.7, d.y));
	clear = mix(clear, vec3(0.10, 0.52, 0.50), smoothstep(0.0, 0.85, d.y));
	float s = max(dot(d, sun_dir), 0.0);
	clear += vec3(0.10, 0.34, 0.30) * pow(s, 5.0);
	vec3 foul = mix(vec3(0.075, 0.080, 0.062), vec3(0.120, 0.125, 0.095), smoothstep(-0.3, 0.8, d.y));
	return mix(foul, clear, under_clean) * (mood.y + mood.x + 0.3 * mood.z);
}

float water_haze(float dist) {
	return 1.0 - exp(-max(dist - 0.6, 0.0) * mix(0.13, 0.046, under_clean));
}

// The net of light on the sea bed.
float caustic(vec2 p) {
	vec2 q = mod(p * 1.15, 6.28318) - 250.0;
	vec2 i = q;
	float c = 1.0;
	for (int n = 0; n < 4; n++) {
		float t = clock * 0.55 * (1.0 - (3.5 / float(n + 1)));
		i = q + vec2(cos(t - i.x) + sin(t + i.y), sin(t - i.y) + cos(t + i.x));
		c += 1.0 / length(vec2(q.x / (sin(i.x + t) / 0.005), q.y / (cos(i.y + t) / 0.005)));
	}
	c = 1.17 - pow(c / 4.0, 1.4);
	return clamp(pow(abs(c), 8.0), 0.0, 1.6);
}

// What the sea takes out of the light on its way down to y.
vec3 sunk(float y) {
	return exp(-max(-y, 0.0) * mix(vec3(0.20, 0.20, 0.26), vec3(0.075, 0.018, 0.020), max(under_clean, mood.y)));
}
