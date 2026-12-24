shader_type spatial;
// Open water round the ferry: dark blue, slow, with rings where something falls in (channel.gd ripple()).
// No glare from sun or giant: at a low angle it turned the whole sheet white, like snow.
render_mode diffuse_burley, specular_disabled;

uniform vec4 rings[6];  // x, z, when it began (seconds of `now`), strength
uniform float now = 0.0;

varying vec2 at;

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
	at = VERTEX.xz;
}

void fragment() {
	vec2 slope = vec2(vnoise(at * 1.1 + TIME * vec2(0.21, 0.09)) - vnoise(at * 1.1 + vec2(3.7) - TIME * vec2(0.12, 0.17)),
		vnoise(at * 1.4 - TIME * vec2(0.1, 0.2)) - vnoise(at * 1.2 + vec2(8.1) + TIME * vec2(0.16, 0.05))) * 0.09;
	float crest = 0.0;
	for (int i = 0; i < 6; i++) {
		float age = now - rings[i].z;
		if (rings[i].w <= 0.0 || age < 0.0 || age > 5.0) {
			continue;
		}
		vec2 d = at - rings[i].xy;
		float r = length(d);
		float front = age * 1.7;
		float wave = sin((r - front) * 7.0) * exp(-abs(r - front) * 1.5) * exp(-age * 0.75) * rings[i].w;
		slope += d / max(r, 0.05) * wave * 0.55;
		crest += max(wave, 0.0);
	}
	vec3 deep = mix(vec3(0.012, 0.05, 0.09), vec3(0.02, 0.085, 0.13), vnoise(at * 0.35));
	ALBEDO = deep + vec3(0.1, 0.19, 0.24) * crest * 0.6;
	vec3 n = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(-slope.x, 0.0, -slope.y, 0.0)).xyz);
	NORMAL = n;
	ROUGHNESS = 0.22;
	SPECULAR = 0.4;
}
