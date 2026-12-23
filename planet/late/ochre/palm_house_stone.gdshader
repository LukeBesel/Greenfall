shader_type spatial;
// [late works] The Palm House's sandstone: cut blocks with real joints where UV2 gives a block's size (metres),
// plain dressed stone elsewhere. No tangents: the relief comes from the height itself.
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 stone : source_color = vec3(0.69, 0.53, 0.385);
uniform vec3 pale : source_color = vec3(0.79, 0.68, 0.545);
uniform float night = 0.0;
uniform float wet = 0.0;
varying vec3 op;
varying vec3 on;

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }

void vertex() { op = VERTEX; on = NORMAL; }

void fragment() {
	vec3 a = abs(on);
	vec2 p = a.y > max(a.x, a.z) ? op.xz : (a.x > a.z ? op.zy : op.xy);
	float tex = dot(texture(grain, p * 0.31).rgb, vec3(0.4, 0.4, 0.2)) / 0.47;
	float tex2 = dot(texture(grain, p * 1.3 + 0.37).rgb, vec3(0.4, 0.4, 0.2)) / 0.47;
	float g = mix(1.0, tex, 0.75) * mix(1.0, tex2, 0.45);
	float seed = 0.5;
	float joint = 0.0;
	float h = (tex2 - 1.0) * 0.010 + (tex - 1.0) * 0.012;
	if (UV2.x > 0.0) {
		vec2 q = UV / UV2;
		q.x += 0.5 * mod(floor(q.y), 2.0) + 0.13 * h21(vec2(floor(q.y), 4.0));
		vec2 px = fwidth(UV);
		vec2 d = (0.5 - abs(fract(q) - 0.5)) * UV2;
		seed = h21(floor(q) + 9.0);
		vec2 cov = 1.0 - smoothstep(vec2(0.006), vec2(0.016) + px, d);
		joint = max(cov.x, cov.y) * min(1.0, 0.022 / max(max(px.x, px.y), 0.022));
		h -= max(1.0 - smoothstep(0.0, 0.035, d.x), 1.0 - smoothstep(0.0, 0.035, d.y)) * 0.02;
	}
	vec3 c = mix(stone, pale, clamp(0.2 + seed * 0.62 + (vn(p * 0.6) - 0.5) * 0.5, 0.0, 1.0)) * g;
	c = mix(c, c * vec3(0.93, 0.8, 0.72), step(0.86, seed) * 0.8);
	c = mix(c, stone * 0.34, joint * 0.8);
	c = mix(c, pale * 1.02, COLOR.r * 0.22 * (1.0 - joint));
	// Sand and damp at the foot of the outer walls.
	float foot = (1.0 - smoothstep(-0.9, 0.5, op.y + (vn(p * 1.7) - 0.5) * 0.6)) * step(a.y, 0.6);
	c = mix(c, c * vec3(0.78, 0.66, 0.56), foot * 0.6);
	c *= mix(0.62, 1.0, COLOR.g);
	c = mix(c, c * vec3(0.5, 0.52, 0.5), wet);
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL);
	vec3 r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	float close = 1.0 - smoothstep(12.0, 40.0, length(VERTEX));
	NORMAL = normalize(abs(det) * NORMAL - grad * close);
	// Paler than the sand but not white in the sun; outside it goes dark with the night, inside the lamps keep it.
	float inside = step(abs(op.x), 12.45) * step(op.z, 13.95) * step(-20.4, op.z) * step(-0.3, op.y);
	ALBEDO = c * mix(0.66, mix(0.24, 0.5, inside), night);
	ROUGHNESS = mix(0.88, 0.35, wet);
	SPECULAR = mix(0.25, 0.5, wet);
	AO = COLOR.g;
	EMISSION = c * vec3(1.0, 0.55, 0.24) * night * COLOR.b * 0.12;
}
