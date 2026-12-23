shader_type spatial;
// [moments] The clean share of a planet as green land on its globe (story/finish/moment_flight.gd).
// `map` holds, for every point, the share of the globe that lies nearer to a lit base than it does:
// all land under `share` is green, so the green is exactly as much of the globe as the game counts.
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D map : repeat_enable, filter_linear;
uniform float share = 0.0;
uniform float was = 0.0;       // the share when he left: what lies between is new
uniform float fresh = 0.0;     // how clearly the new land stands out
uniform vec3 green_a = vec3(0.10, 0.22, 0.07);
uniform vec3 green_b = vec3(0.26, 0.40, 0.13);
uniform vec3 sun_dir = vec3(-0.6, 0.35, 0.72);
uniform vec3 sun_col = vec3(1.0, 0.95, 0.85);
varying vec3 o_p;
varying vec3 w_n;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	o_p = VERTEX;
	w_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 p = normalize(o_p);
	float n = vnoise(p * 13.0) * 0.5 + vnoise(p * 31.0) * 0.32 + vnoise(p * 74.0) * 0.18;
	float at = textureLod(map, vec2(atan(p.x, p.z) / 6.2831853 + 0.5, acos(clamp(p.y, -1.0, 1.0)) / 3.14159265), 0.0).r;
	// The ragged edge evens out over the globe, and closes at the two ends.
	float ragged = (n - 0.5) * 0.16 * smoothstep(0.0, 0.05, share) * smoothstep(1.0, 0.9, share);
	float edge = 0.012;
	float on = smoothstep(share + edge, share - edge, at + ragged) * step(0.0005, share);
	float old = smoothstep(was + edge, was - edge, at + ragged);
	float day = smoothstep(-0.1, 0.55, dot(normalize(w_n), normalize(sun_dir)));
	vec3 col = mix(green_a, green_b, smoothstep(0.3, 0.7, n));
	float young = on * (1.0 - old) * fresh;
	col = mix(col, green_b * 1.5 + vec3(0.03, 0.09, 0.02), young * 0.75);
	ALBEDO = col * (sun_col * day * 1.05 + vec3(0.02, 0.025, 0.035)) + green_b * young * 0.12;
	// Thinner over the bare patches between, so the ground still shows through.
	ALPHA = on * mix(0.62, 0.9, smoothstep(0.25, 0.6, n));
}
