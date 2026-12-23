shader_type spatial;
// [late works] The Warm House's dark mountain stone. UV2: a block's size in metres (0: a boulder or a plain face).
// CUSTOM0: r warmth of the lamps on it by night, g wet, b how much snow lies on what faces up, a 1 glazed teal (pools).
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 stone : source_color = vec3(0.34, 0.35, 0.37);
uniform vec3 pale : source_color = vec3(0.52, 0.52, 0.51);
uniform vec3 tile : source_color = vec3(0.36, 0.44, 0.39);
uniform float night = 0.0;
varying vec4 tag;
varying vec3 op;
varying vec3 on;

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }

void vertex() { tag = CUSTOM0; op = VERTEX; on = NORMAL; }

void fragment() {
	vec3 a = abs(on);
	vec2 p = a.y > max(a.x, a.z) ? op.xz : (a.x > a.z ? op.zy : op.xy);
	float tex = dot(texture(grain, p * 0.27).rgb, vec3(0.34)) / 0.5;
	float tex2 = dot(texture(grain, p * 1.1 + 0.37).rgb, vec3(0.34)) / 0.5;
	float g = mix(1.0, tex, 0.7) * mix(1.0, tex2, 0.55);
	float seed = vn(p * 0.35);
	float joint = 0.0;
	float h = (tex2 - 1.0) * 0.016 + (tex - 1.0) * 0.02;
	if (UV2.x > 0.0) {
		vec2 q = UV / UV2;
		float row = floor(q.y);
		q.x = q.x * mix(0.8, 1.25, h21(vec2(row, 7.0))) + h21(vec2(row, 4.0)) * 5.0;
		vec2 px = fwidth(UV) + 1e-5;
		vec2 d = (0.5 - abs(fract(q) - 0.5)) * UV2;
		seed = h21(floor(q) + 9.0);
		vec2 wob = vec2(vn(p * 9.0), vn(p * 9.0 + 5.0)) * 0.008;
		vec2 cov = 1.0 - smoothstep(vec2(0.005), vec2(0.018) + px, d + wob - 0.004);
		joint = max(cov.x, cov.y) * min(1.0, 0.024 / max(max(px.x, px.y), 0.024));
		h -= max(1.0 - smoothstep(0.0, 0.04, d.x), 1.0 - smoothstep(0.0, 0.04, d.y)) * 0.022;
	}
	vec3 c = mix(stone, pale, clamp(0.08 + seed * 0.7 + (vn(p * 0.5) - 0.5) * 0.5, 0.0, 1.0)) * g;
	c = mix(c, c * vec3(1.16, 0.95, 0.76), step(0.8, h21(vec2(seed, 2.0))) * 0.7);  // a rusty block here and there
	c = mix(c, stone * 0.3, joint * 0.85);
	c = mix(c, pale * 0.95, COLOR.r * 0.3 * (1.0 - joint));
	float wet = tag.g;
	c = mix(c, c * vec3(0.5, 0.55, 0.56), wet);
	float glaze = step(0.5, tag.a);
	vec3 tl = tile * (0.7 + 0.5 * seed) * (1.0 - joint * 0.45) * (0.85 + 0.2 * tex);
	c = mix(c, tl, glaze);
	c *= mix(0.6, 1.0, COLOR.g);
	// Snow blown into the lee and lying on what faces up.
	float lie = smoothstep(0.55, 0.9, on.y) * tag.b;
	float snow = smoothstep(0.5, 0.64, lie * (0.42 + 0.75 * vn(p * 0.55 + 3.0) + 0.22 * (vn(p * 5.0) - 0.5)));
	c = mix(c, vec3(0.8, 0.87, 0.95), snow);
	h = mix(h, vn(p * 3.0) * 0.02, snow);
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL);
	vec3 r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	float close = 1.0 - smoothstep(12.0, 45.0, length(VERTEX));
	NORMAL = normalize(abs(det) * NORMAL - grad * close);
	ALBEDO = c;
	ROUGHNESS = mix(mix(0.88, 0.3, max(wet, glaze)), 0.8, snow);
	SPECULAR = mix(0.25, 0.5, max(wet, glaze));
	AO = COLOR.g;
	EMISSION = c * vec3(1.0, 0.6, 0.32) * night * tag.r * 0.35 + tl * glaze * mix(0.05, 0.4, night);
}
