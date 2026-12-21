shader_type spatial;
// [planet-looks] A planet's coat on its junk (SphereJunkView.coat, PlanetLook.junk tint): dust,
// frost, salt or rust settled mostly on the upward faces (up = away from the globe's centre),
// patchy by world position. Drawn as the junk MultiMeshes' material_overlay; never on Verdance.
render_mode blend_mix, depth_draw_never, cull_back, specular_disabled;

uniform vec3 coat : source_color = vec3(0.8, 0.6, 0.4);
uniform float amount : hint_range(0.0, 1.0) = 0.5;
uniform vec3 centre = vec3(0.0);

varying vec3 w_pos;
varying vec3 w_nrm;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void fragment() {
	vec3 up = normalize(w_pos - centre);
	float top = smoothstep(-0.15, 0.75, dot(normalize(w_nrm), up));
	float patch = smoothstep(0.25, 0.75, noise3(w_pos * 2.3) * 0.7 + noise3(w_pos * 9.0) * 0.3);
	float a = amount * mix(0.25, 1.0, top) * mix(0.45, 1.0, patch);
	ALBEDO = coat * mix(0.85, 1.08, noise3(w_pos * 14.0));
	ROUGHNESS = 1.0;
	ALPHA = clamp(a, 0.0, 0.92);
}
