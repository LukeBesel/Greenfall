shader_type spatial;
// The spring tide over the flats round the Pan Light, on the night of the big wind only
// (wind_watch.gd). A sheet of sea bent round the planet: long slow swell with the wind, foam on the
// crests, the night sky's colour on it, and the lamp's beam caught by every wave that faces it.
render_mode specular_schlick_ggx, cull_disabled, ambient_light_disabled, shadows_disabled;

uniform float sea_r = 2394.0;      // metres from the planet's middle to the calm surface
uniform float eye_r = 2407.0;      // and to the sheet's own origin
uniform vec2 wind = vec2(1.0, 0.0);
uniform float swell_m = 0.8;
uniform float storm = 1.0;         // 1 the full storm .. 0 a quiet sea
uniform vec3 sky_col = vec3(0.05, 0.09, 0.11);
uniform vec3 deep_col = vec3(0.011, 0.034, 0.043);
uniform vec3 glass_col = vec3(0.036, 0.115, 0.122);
uniform vec3 foam_col = vec3(0.3, 0.38, 0.4);

uniform float clock = 0.0;          // seconds, wind_watch.gd's own: what floats keeps time with it

varying vec2 flat_at;

float hash2(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1137));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

// wind_watch.gd swell() is the same sum: what floats rides on it.
vec3 swell(vec2 p, float t) {
	vec2 w1 = wind * 0.137 + vec2(-wind.y, wind.x) * 0.031;
	vec2 w2 = wind * 0.189 - vec2(-wind.y, wind.x) * 0.078;
	vec2 w3 = wind * 0.300 + vec2(-wind.y, wind.x) * 0.139;
	float a = dot(p, w1) - t * 0.72;
	float b = dot(p, w2) - t * 0.94 + 1.7;
	float c = dot(p, w3) - t * 1.31 + 4.2;
	return vec3(sin(a) * 0.5 + sin(b) * 0.32 + sin(c) * 0.18,
		w1 * cos(a) * 0.5 + w2 * cos(b) * 0.32 + w3 * cos(c) * 0.18);
}

void vertex() {
	flat_at = VERTEX.xz;
	float lift = swell_m * mix(0.25, 1.0, storm);
	VERTEX.y = sqrt(max(sea_r * sea_r - dot(flat_at, flat_at), 1.0)) - eye_r + swell(flat_at, clock).x * lift;
}

void fragment() {
	float lift = swell_m * mix(0.25, 1.0, storm);
	vec3 s = swell(flat_at, clock);
	float far = length(flat_at);
	float px = max(length(dFdx(flat_at)), length(dFdy(flat_at)));
	float fine = 1.0 - smoothstep(0.3, 1.6, px);
	float mid = 1.0 - smoothstep(1.2, 5.0, px);
	// Chop: two sheets of noise running over the swell.
	vec2 side = vec2(-wind.y, wind.x);
	vec2 q = vec2(dot(flat_at, wind), dot(flat_at, side));
	const float STEP_M = 0.35;
	vec2 c1 = q * vec2(0.55, 0.32) - vec2(clock * 0.75, 0.0);
	float n0 = vnoise(c1);
	vec2 g1 = (vec2(vnoise(c1 + vec2(STEP_M, 0.0)), vnoise(c1 + vec2(0.0, STEP_M))) - n0) / STEP_M;
	vec2 c2 = q * vec2(2.1, 1.35) - vec2(clock * 1.5, clock * 0.2);
	float n1 = vnoise(c2);
	vec2 g2 = (vec2(vnoise(c2 + vec2(STEP_M, 0.0)), vnoise(c2 + vec2(0.0, STEP_M))) - n1) / STEP_M;
	vec2 bend = (g1 * vec2(0.55, 0.32) * 0.85 * mid + g2 * vec2(2.1, 1.35) * 0.13 * fine) * mix(0.35, 1.0, storm);
	vec2 slope = s.yz * lift + wind * bend.x + side * bend.y;
	vec3 n = normalize(vec3(-slope.x, 1.0, -slope.y));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	float crest = s.x * 0.5 + 0.5;
	vec3 col = mix(deep_col, glass_col, smoothstep(0.45, 1.0, crest + (n0 - 0.5) * 0.35));
	float cap = smoothstep(0.7, 0.94, crest * 0.74 + n0 * 0.42) * smoothstep(0.35, 0.75, n1 * mix(0.6, 1.0, fine) + 0.18);
	float line = smoothstep(0.68, 0.88, vnoise(q * vec2(0.045, 0.6) - vec2(clock * 0.05, n0 * 0.6))) * mix(0.3, n1, fine);
	float white = clamp(cap + line * 0.3, 0.0, 1.0) * mix(0.12, 1.0, storm);
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float mirror = 0.03 + 0.97 * pow(1.0 - face, 5.0);
	ALBEDO = mix(col * 3.0, vec3(0.62, 0.7, 0.7), white);
	EMISSION = mix(col, foam_col * 0.4, white) + sky_col * (0.16 + 0.84 * min(mirror, 0.6)) * (1.0 - white);
	ROUGHNESS = mix(0.32, 0.9, white);
	SPECULAR = 0.5;
	METALLIC = 0.0;
}

// The lamp lights the water itself too: spray and lather, not only the slopes that face it.
void light() {
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += (LIGHT_IS_DIRECTIONAL ? ndl : 0.12 + 0.88 * smoothstep(0.0, 0.5, ndl)) * ATTENUATION * LIGHT_COLOR / PI;
	vec3 h = normalize(VIEW + LIGHT);
	float ndh = clamp(dot(NORMAL, h), 0.0, 1.0);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * pow(ndh, 60.0) * 0.35 * (1.0 - ROUGHNESS);
}
