// [tw-lost] What all things under the water glass share (lost_wreck.gd): the light net the waves
// throw down, the blue-green distance, and the soft shadow and plumb ring right below the hook.

uniform vec4 hook_at = vec4(0.0, 100.0, 0.0, 0.0);  // the hook's tip (world), w = how much its plumb shows
uniform vec3 sun_dir = vec3(0.28, 0.9, -0.2);       // towards the sun
uniform vec3 water_col : source_color = vec3(0.07, 0.39, 0.5);
uniform vec3 deep_col : source_color = vec3(0.012, 0.15, 0.225);

varying vec3 wpos;
varying float web;

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	return vnoise(p) * 0.52 + vnoise(p * 2.07 + 13.1) * 0.28 + vnoise(p * 4.3 + 7.7) * 0.2;
}

// The bright cells of light under a rippled surface.
float web_layer(vec2 uv, float t) {
	vec2 p = mod(uv * 6.2831853, 6.2831853) - 250.0;
	vec2 i = p;
	float c = 1.0;
	for (int n = 0; n < 4; n++) {
		float tt = t * (1.0 - (3.5 / float(n + 1)));
		i = p + vec2(cos(tt - i.x) + sin(tt + i.y), sin(tt - i.y) + cos(tt + i.x));
		c += 1.0 / length(vec2(p.x / (sin(i.x + tt) / 0.005), p.y / (cos(i.y + tt) / 0.005)));
	}
	c = 1.17 - pow(c / 4.0, 1.4);
	return clamp(pow(abs(c), 8.0), 0.0, 1.6);
}

float light_web(vec3 w) {
	vec2 p = w.xz + sun_dir.xz / sun_dir.y * (11.0 - w.y);
	p += (vec2(vnoise(p * 0.35), vnoise(p * 0.35 + 31.7)) - 0.5) * 1.1;  // breaks the tile
	float w1 = web_layer(p * 0.2, TIME * 0.42);
	float w2 = web_layer(p.yx * 0.117 + 0.37, TIME * 0.31);
	return pow(w1, 1.25) * 1.15 + pow(w2, 1.25) * 0.7;
}

// Red goes first on the way through water.
vec3 through_water(vec3 c, float dist) {
	return c * exp(-max(dist - 3.0, 0.0) * vec3(0.021, 0.003, 0.006));
}

vec4 water_fog(float dist, vec3 view_ray) {
	float veil = 1.0 - exp(-pow(max(dist - 5.0, 0.0) * 0.043, 1.5));
	float up = clamp(1.0 + view_ray.y * 1.1, 0.0, 1.0);  // looking along the ground there is more light
	return vec4(mix(deep_col, water_col, 0.42 + up * 0.55), clamp(max(veil, smoothstep(22.0, 40.0, dist)), 0.0, 1.0));
}

vec3 under_hook(vec3 c) {
	if (hook_at.w < 0.01 || wpos.y > hook_at.y + 0.05) { return c; }
	float r = distance(wpos.xz, hook_at.xz);
	float drop = clamp((hook_at.y - wpos.y) / 5.0, 0.0, 1.0);
	float soft = mix(0.2, 0.42, drop);
	c *= 1.0 - 0.72 * hook_at.w * exp(-r * r / (soft * soft));
	float px = fwidth(r) + 0.006;
	float ring = 1.0 - smoothstep(0.012, 0.012 + px * 1.6, abs(r - mix(0.16, 0.34, drop)));
	float dot_ = 1.0 - smoothstep(0.035, 0.035 + px * 1.5, r);
	return mix(c, vec3(0.62, 0.95, 1.0), max(ring * 0.5, dot_ * 0.85) * hook_at.w);
}
