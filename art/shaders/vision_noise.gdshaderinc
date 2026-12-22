// Shared by the visions on the old TVs (story/vision_scenes.gd): cheap value noise and the
// caustic net of sunlit water.
float vh21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vh31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float vn2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(vh21(i), vh21(i + vec2(1, 0)), f.x), mix(vh21(i + vec2(0, 1)), vh21(i + vec2(1, 1)), f.x), f.y);
}

float vn3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(vh31(i), vh31(i + vec3(1, 0, 0)), f.x), mix(vh31(i + vec3(0, 1, 0)), vh31(i + vec3(1, 1, 0)), f.x), f.y);
	float b = mix(mix(vh31(i + vec3(0, 0, 1)), vh31(i + vec3(1, 0, 1)), f.x), mix(vh31(i + vec3(0, 1, 1)), vh31(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(a, b, f.z);
}

float vfbm(vec2 p) {
	return vn2(p) * 0.5 + vn2(p * 2.03 + 7.1) * 0.27 + vn2(p * 4.1 + 3.7) * 0.15 + vn2(p * 8.3 + 1.9) * 0.08;
}

// The bright net that waves draw on the bottom of a shallow sea. p in metres.
float vcaustic(vec2 p, float t) {
	vec2 q = p * 0.55;
	vec2 i = q;
	float c = 1.0;
	for (int n = 0; n < 4; n++) {
		float k = t * (1.0 - (3.2 / float(n + 1)));
		i = q + vec2(cos(k - i.x) + sin(k + i.y), sin(k - i.y) + cos(k + i.x));
		c += 1.0 / length(vec2(q.x / (sin(i.x + k) / 0.005), q.y / (cos(i.y + k) / 0.005)) + 0.0001);
	}
	c /= 4.0;
	c = 1.17 - pow(c, 1.4);
	return clamp(pow(abs(c), 8.0), 0.0, 3.0);
}
