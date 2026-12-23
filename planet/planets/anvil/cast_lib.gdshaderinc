// What the shaders of the casting yard share (cast_*.gdshader): noise, the colours of hot metal,
// bumps without tangents. Everything is measured in the model's own metres: at 3.7 km from the
// planet's middle, world positions have no grain left.
float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	return vn(p) * 0.55 + vn(p * 2.03 + 11.7) * 0.3 + vn(p * 4.1 + 3.1) * 0.15;
}

float h31(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float n3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm3(vec3 p) {
	return n3(p) * 0.55 + n3(p * 2.03 + 7.1) * 0.3 + n3(p * 4.1 + 3.3) * 0.15;
}

// Glowing metal by temperature (as finish_melt.gdshader): dull red, orange, yellow, a pale core.
vec3 hot_ramp(float t) {
	vec3 c = mix(vec3(0.0), vec3(0.5, 0.025, 0.0), smoothstep(0.06, 0.38, t));
	c = mix(c, vec3(1.0, 0.2, 0.02), smoothstep(0.3, 0.62, t));
	c = mix(c, vec3(1.0, 0.52, 0.09), smoothstep(0.58, 0.84, t));
	return mix(c, vec3(1.0, 0.86, 0.5), smoothstep(0.84, 1.12, t));
}

// The view normal bent by a height h (metres) at view position v.
vec3 bumped(vec3 v, vec3 n, float h) {
	vec3 dx = dFdx(v);
	vec3 dy = dFdy(v);
	vec3 r1 = cross(dy, n);
	vec3 r2 = cross(n, dx);
	float det = dot(dx, r1);
	vec3 g = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	return normalize(max(abs(det), 1e-9) * n - g);
}
