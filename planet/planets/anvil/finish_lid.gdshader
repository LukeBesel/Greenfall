shader_type spatial;
// [anvil-finish] The lid of smoke over Anvil (finish_air.gd): a dome round the camera, in front of
// the planet's own sky. Thick, slow, lit red from the furnaces below. `open` 0 = shut; as it rises
// a tear starts at `rip_at` and runs along `rip_dir`, its ragged edges lit by the sun behind it,
// until nothing is left and the real sky stands there.
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float clock = 0.0;
uniform float open = 0.0;
uniform vec2 rip_at = vec2(-1.2, -1.0);         // on the lid: view direction xz / height
uniform vec2 rip_dir = vec2(0.8, -0.6);
uniform vec3 sun_dir = vec3(-0.8, 0.3, -0.5);   // site axes
uniform vec3 dark_col = vec3(0.085, 0.062, 0.054);
uniform vec3 warm_col = vec3(0.36, 0.215, 0.14);
uniform vec3 glow_col = vec3(0.95, 0.22, 0.045);
uniform vec3 air_col = vec3(0.3, 0.15, 0.09);   // the haze the far ground sinks into
uniform vec3 rim_col = vec3(1.0, 0.66, 0.34);
uniform float glow = 1.0;
uniform float fine = 1.0;                       // 0 on Low: fewer layers

varying vec3 v_dir;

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

float fbm(vec2 p) {
	float s = vn(p) * 0.5 + vn(p * 2.03 + 11.7) * 0.27 + vn(p * 4.1 + 3.1) * 0.14;
	if (fine > 0.5) {
		s += vn(p * 8.3 + 7.7) * 0.07;
	}
	return s;
}

void vertex() {
	v_dir = VERTEX;
}

void fragment() {
	vec3 d = normalize(v_dir);
	float e = d.y;
	vec2 p = d.xz / (max(e, 0.0) + 0.17);
	vec2 w = p * 0.95 - vec2(0.83, 0.56) * clock * 0.03;
	vec2 warp = vec2(vn(w * 1.1 + 3.0), vn(w * 1.1 + 19.0)) * 1.3;
	float n1 = fbm(w + warp);
	float n2 = fbm(w * 2.7 + warp * 1.6 + vec2(clock * 0.02, 0.0));
	float n = n1 * 0.65 + n2 * 0.35;
	// The tear: a long opening that widens; the smoke's own shape frays its edge.
	vec2 q = p - rip_at;
	float m = length(vec2(dot(q, rip_dir) * 0.42, dot(q, vec2(-rip_dir.y, rip_dir.x))));
	float hole = open * 9.5 - 0.75 - m + (n - 0.48) * mix(2.6, 4.5, open);
	float gone = smoothstep(-0.28, 0.42, hole);
	float body = smoothstep(0.3, 0.68, n);
	vec3 c = mix(warm_col, dark_col, body);
	c = mix(c, dark_col * 0.8, smoothstep(0.15, 1.0, e) * 0.4);
	float under = exp(-max(e, 0.0) * 5.5);
	c += glow_col * under * glow * (0.12 + 0.5 * (1.0 - body)) * 0.55;
	c = mix(c, air_col, exp(-max(e, 0.0) * 15.0) * 0.85);
	// The sun finds the edges first.
	float toward = pow(max(dot(d, sun_dir), 0.0), 2.0);
	float edge = smoothstep(-1.5, -0.1, hole) * step(0.0005, open);
	c += rim_col * edge * edge * (0.12 + 0.95 * toward) * (0.45 + 0.75 * (1.0 - body));
	ALBEDO = c;
	ALPHA = (1.0 - gone) * smoothstep(-0.03, 0.012, e) * mix(0.93, 1.0, body);
}
