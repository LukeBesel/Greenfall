shader_type spatial;
// Derrick Nine's sledge roads (jobs/sledges.gd): a ribbon on the snow. UV.x: metres from the road's
// middle, UV.y: metres along it.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled;

uniform bool runners = false; // the two lines a sledge leaves; else the old packed road under them
uniform float upto = 9999.0; // drawn this far along

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1130));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// Drawn a hand's breadth nearer to the eye, so that no bump of the snow comes through.
void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz *= 1.0 - 0.12 / max(length(v.xyz), 1.0);
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	float n = noise(UV * vec2(2.4, 0.7));
	float ends = smoothstep(0.0, 1.5, UV.y) * (1.0 - smoothstep(upto - 0.25, upto, UV.y));
	if (runners) {
		float off = abs(abs(UV.x) - 0.8);
		float cut = 1.0 - smoothstep(0.045, 0.1, off);
		// The snow pressed up beside each runner catches the light.
		float lip = smoothstep(0.08, 0.13, off) * (1.0 - smoothstep(0.15, 0.27, off));
		ALBEDO = mix(vec3(0.72, 0.8, 0.9), vec3(0.23, 0.32, 0.45), cut);
		ALPHA = max(cut * (0.62 + 0.25 * n), lip * 0.4 * n) * ends;
	} else {
		float edge = 1.0 - smoothstep(1.15, 1.75, abs(UV.x) + (n - 0.5) * 0.7);
		float far = fwidth(UV.x) * 4.0;
		float comb = mix(0.5 + 0.5 * sin(UV.x * 26.0), 0.5, clamp(far, 0.0, 1.0));
		ALBEDO = mix(vec3(0.24, 0.32, 0.44), vec3(0.42, 0.51, 0.63), comb * 0.7 + n * 0.3);
		ALPHA = edge * (0.3 + 0.2 * n) * ends;
	}
	ROUGHNESS = 0.95;
}
