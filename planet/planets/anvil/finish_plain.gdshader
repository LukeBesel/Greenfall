shader_type spatial;
// [anvil-finish] The plain and the hills beyond the site in Anvil's finish film (finish_scene.gd).
// Matte on purpose: the site's own ground shader has a sheen that turned the whole plain pale sand
// against the low sun. Patches of dust, soot and old spill, and over them the green as it comes.
render_mode diffuse_lambert, specular_disabled;

uniform vec3 dust_col = vec3(0.56, 0.2, 0.1);
uniform vec3 rock_col = vec3(0.4, 0.2, 0.13);
uniform float green = 0.0;                      // 0 bare .. 1 grown over
uniform mat4 to_site = mat4(1.0);               // world to site metres

varying vec3 wp;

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
	wp = (to_site * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wp.xz;
	float far = length(VERTEX);
	float big = vn(p * 0.006 + 3.0) * 0.6 + vn(p * 0.019) * 0.4;
	float mid = vn(p * 0.05 + 9.0) * 0.6 + vn(p * 0.13 + 2.0) * 0.4;
	// Finer grain only where it is wider than a pixel.
	float fine = mix(vn(p * 0.9) * 0.5 + vn(p * 2.3) * 0.5, 0.5, smoothstep(40.0, 160.0, far));
	vec3 bare = mix(rock_col, dust_col, smoothstep(0.25, 0.7, big * 0.6 + mid * 0.4));
	bare *= 0.72 + 0.4 * mid + 0.3 * (fine - 0.5);
	bare *= 1.0 - 0.5 * smoothstep(0.6, 0.8, vn(p * 0.017 + 40.0));  // old spill and soot
	vec3 grass = mix(vec3(0.075, 0.125, 0.035), vec3(0.17, 0.2, 0.06), smoothstep(0.3, 0.7, mid));
	grass = mix(grass, vec3(0.23, 0.13, 0.055), 0.45 * smoothstep(0.58, 0.75, big));  // red-leaf drifts
	grass *= 1.1 + 0.6 * fine;
	float g = smoothstep(0.0, 0.3, green * 1.35 - (mid * 0.55 + big * 0.45));
	ALBEDO = mix(bare, grass, g * 0.94);
	ROUGHNESS = 1.0;
}
