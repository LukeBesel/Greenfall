shader_type spatial;
// Pipe Bend, on the snow (pulse.gd). UV.x: 0 in the middle, 1 at the rim of the drawn piece.
//   track false: the ground the pipe's last coil has thawed, `open` 0 to 1: wet earth, then moss
//   track true:  the furrow half a collar left as it rolled away
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley;

uniform bool track = false;
uniform float open = 0.0;
uniform sampler2D moss_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 at;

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

void vertex() {
	at = VERTEX;
}

void fragment() {
	float a = vn(at.xz * 1.3 + 40.0);
	float b = vn(at.xz * 4.7 + 40.0) * 0.6 + vn(at.xz * 13.0) * 0.4;
	if (track) {
		float rung = 0.75 + 0.25 * smoothstep(0.35, 0.65, vn(vec2(UV.y * 3.1, 2.0)));
		float x = UV.x + (b - 0.5) * 0.3;
		float rim = smoothstep(0.42, 0.7, x) * (1.0 - smoothstep(0.7, 1.0, x));  // snow pushed aside
		ALPHA = max((1.0 - smoothstep(0.38, 0.62, x)) * 0.6 * rung, rim * 0.42);
		ALBEDO = mix(vec3(0.21, 0.29, 0.42), vec3(0.66, 0.73, 0.83), rim);
		ROUGHNESS = 0.9;
	} else {
		float r = UV.x + (a - 0.5) * 0.3 + (b - 0.5) * 0.1;
		float melt = 1.0 - smoothstep(open * 0.95 - 0.2, open * 0.95 + 0.02, r);
		float green = 1.0 - smoothstep(open * 0.72 - 0.22, open * 0.72, r + (b - 0.5) * 0.25);
		vec3 earth = mix(vec3(0.075, 0.06, 0.05), vec3(0.16, 0.13, 0.105), b);
		vec3 moss = texture(moss_tex, at.xz * 0.55).rgb * vec3(0.42, 0.52, 0.26) * (0.6 + 0.6 * a);
		ALBEDO = mix(earth, moss, green * 0.92);
		ROUGHNESS = mix(0.38, 0.9, green);
		SPECULAR = 0.35;
		ALPHA = melt * step(0.01, open) * (1.0 - smoothstep(0.94, 1.0, UV.x));
	}
}
