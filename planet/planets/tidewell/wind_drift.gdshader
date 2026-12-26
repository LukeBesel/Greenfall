shader_type spatial;
// What the wind carries along the ground near Lumi (wind_streaks.gd): long thin veils of spray,
// grains of sand and a few leaves. CUSTOM0.w: 0 a veil, 1 a grain, 2 a leaf.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 box = vec3(26.0, 2.4, 26.0);
uniform vec3 gone = vec3(0.0);
uniform float blow = 0.0;        // 0 nothing goes .. 1 a full gust
uniform float leaves = 1.0;
uniform vec3 light : source_color = vec3(1.0);

varying flat float kind;
varying float shown;
varying float tone;

void vertex() {
	vec3 seed = CUSTOM0.xyz;
	kind = CUSTOM0.w;
	tone = seed.z;
	vec3 at = mod(vec3(seed.x * box.x + gone.x * mix(0.8, 1.0, step(0.5, kind)), 0.0, seed.z * box.z + gone.z), vec3(box.x, 1.0, box.z)) - vec3(box.x, 0.0, box.z) * 0.5;
	float t = TIME + seed.x * 40.0;
	at.y = 0.06 + seed.y * seed.y * box.y;
	vec3 off;
	if (kind < 0.5) {
		float x = UV.y * mix(0.7, 1.7, seed.y);
		off = vec3(x, sin((at.x + x) * 1.1 + seed.z * 20.0) * 0.07, sin((at.x + x) * 0.7 + seed.y * 20.0) * 0.12);
		vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
		off += normalize(cross(vec3(1.0, 0.0, 0.0), at - eye) + vec3(1e-5)) * UV.x * mix(0.012, 0.04, seed.z);
	} else if (kind < 1.5) {
		at.y *= 0.45;
		vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
		off = vec3(UV.y * 0.09, 0.0, 0.0) + normalize(cross(vec3(1.0, 0.0, 0.0), at - eye) + vec3(1e-5)) * UV.x * 0.01;
	} else {
		at += vec3(0.0, 0.22 * sin(t * 1.7) + 0.2, 0.5 * sin(t * 0.9));
		float a = t * mix(2.2, 3.6, seed.y);
		float b = t * mix(1.2, 2.1, seed.z);
		vec2 leaf = UV * vec2(0.036, 0.085);
		off = vec3(leaf.y * cos(a) - leaf.x * sin(a) * sin(b), leaf.x * cos(b), leaf.y * sin(a) + leaf.x * cos(a) * sin(b));
	}
	VERTEX = at + off;
	NORMAL = vec3(0.0, 1.0, 0.0);
	float edge = 1.0 - smoothstep(0.36, 0.5, max(abs(at.x) / box.x, abs(at.z) / box.z));
	float rare = kind > 1.5 ? leaves : 1.0;
	shown = edge * smoothstep(seed.y * 0.7, seed.y * 0.7 + 0.3, blow) * rare;
}

void fragment() {
	vec3 col = vec3(0.82, 0.88, 0.88);
	float a = 0.25 * (1.0 - UV.y * UV.y) * (1.0 - UV.x * UV.x);
	if (kind > 1.5) {
		col = mix(vec3(0.3, 0.36, 0.13), vec3(0.5, 0.34, 0.14), tone);
		a = step(abs(UV.x), 1.0 - UV.y * UV.y) * 0.95;
	} else if (kind > 0.5) {
		col = vec3(0.72, 0.65, 0.5);
		a = 0.55 * (1.0 - abs(UV.y)) * (1.0 - abs(UV.x));
	}
	ALBEDO = col * light;
	ALPHA = a * shown;
}
