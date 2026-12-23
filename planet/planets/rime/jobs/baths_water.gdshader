shader_type spatial;
// One of Thaw Springs' three baths while Lumi sets its taps (baths.gd). warm: 0 frozen over, 1 just right,
// above 1 too hot. The dull ice skin melts from the taps' side outward, the water goes from grey to
// turquoise, and too hot it turns milky and simmers. The disc is a unit cylinder, radius 0.5.
render_mode diffuse_burley, specular_schlick_ggx;

instance uniform float warm = 0.0;
instance uniform vec2 inlet = vec2(0.0, 0.4); // the taps, in the disc's own space
instance uniform vec3 wader = vec3(0.0, 0.0, 0.0); // Lumi in the water: x, z in metres, how much
uniform vec3 deep : source_color = vec3(0.03, 0.25, 0.31);
uniform vec3 shallow : source_color = vec3(0.19, 0.46, 0.46);
uniform vec3 dull_deep : source_color = vec3(0.10, 0.15, 0.18);
uniform vec3 dull_shallow : source_color = vec3(0.27, 0.33, 0.35);

varying vec3 lpos;
varying vec2 metres;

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

void vertex() {
	lpos = VERTEX;
	metres = VERTEX.xz * vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[2].xyz));
}

void fragment() {
	float r = length(lpos.xz) * 2.0;
	float big = vnoise(metres * 0.8 + 3.0);
	float grit = vnoise(metres * 4.7);
	float w = clamp(warm, 0.0, 1.0);
	float hot = clamp(warm - 1.0, 0.0, 1.0);

	// Water: deeper in the middle, stones showing pale at the edge.
	float edge = clamp(r + (big - 0.5) * 0.25, 0.0, 1.0);
	float shore = smoothstep(0.2, 0.95, edge);
	float tint = smoothstep(0.15, 1.0, w);
	vec3 water = mix(mix(dull_deep, deep, tint), mix(dull_shallow, shallow, tint), shore);
	water *= 0.86 + 0.2 * grit * shore;
	water = mix(water, vec3(0.62, 0.77, 0.74), hot * (0.55 + 0.25 * big));
	float t = TIME;
	vec2 drift = vec2(vnoise(metres * 2.1 + t * vec2(0.3, 0.13)), vnoise(metres * 3.1 - t * vec2(0.16, 0.27))) - 0.5;
	vec2 at_inlet = metres - inlet * vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[2].xyz));
	float near = length(at_inlet);
	vec2 slope = drift * (0.12 + 0.2 * hot);
	slope += at_inlet / max(near, 0.1) * sin(near * 8.0 - t * 5.0) * 0.07 * exp(-near * 0.8);
	vec2 at_wader = metres - wader.xy;
	float foot = length(at_wader);
	float ring = sin(foot * 9.0 - t * 6.0) * exp(-foot * 1.3) * wader.z;
	slope += at_wader / max(foot, 0.1) * ring * 0.16;
	water += vec3(0.5) * smoothstep(0.83, 0.93, vnoise(metres * 7.0 + vec2(0.0, t * 1.4))) * hot; // it simmers

	// The skin of ice: what is left of it lies farthest from the taps.
	float far = clamp(near / (length(MODEL_MATRIX[0].xyz) * 0.9), 0.0, 1.0);
	float hold = far * 0.62 + (big - 0.5) * 0.35 + (grit - 0.5) * 0.08 + 0.25;
	float gone = w * 1.35 - 0.08;
	float ice = smoothstep(gone - 0.015, gone + 0.015, hold);
	float rim = ice * (1.0 - smoothstep(gone + 0.02, gone + 0.09, hold)); // its wet, bright lip
	float vein = abs(vnoise(metres * 0.7 + vec2(big, grit) * 0.25) - 0.5);
	vec3 skin = mix(vec3(0.17, 0.23, 0.27), vec3(0.3, 0.37, 0.41), big) * (0.85 + 0.3 * grit);
	skin = mix(skin, vec3(0.55, 0.64, 0.69), (1.0 - smoothstep(0.004, 0.02, vein)) * 0.7);
	skin = mix(skin, vec3(0.6, 0.68, 0.73), smoothstep(0.78, 1.0, r) * 0.6);
	skin = mix(skin, vec3(0.66, 0.75, 0.79), rim * 0.7);

	ALBEDO = mix(water, skin, ice);
	NORMAL_MAP = vec3(0.5 + mix(slope, vec2(grit - 0.5, big - 0.5) * 0.05, ice), 1.0);
	ROUGHNESS = mix(0.12, 0.42, ice);
	SPECULAR = mix(0.5, 0.25, ice);
	EMISSION = water * 0.02 * tint * (1.0 - ice);
}
