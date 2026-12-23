shader_type spatial;
// [late works] The Hanging Gardens' furnace brick and floor: UV2 is a brick's size in metres. Sooty near the old
// furnace mouths, mossy in the joints once the garden is grown. Lamps as in hanging_gardens_iron.gdshader.
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 clay : source_color = vec3(0.43, 0.285, 0.23);
uniform vec3 burnt : source_color = vec3(0.27, 0.205, 0.19);
uniform vec3 mortar : source_color = vec3(0.36, 0.31, 0.27);
uniform float moss = 0.0;
uniform float night = 0.0;
uniform vec4 lamps[48];
uniform int lamp_n = 0;
uniform vec3 warm : source_color = vec3(1.0, 0.72, 0.46);
varying vec3 op;
varying vec3 on;

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }

float lamplight(vec3 p, vec3 n) {
	float s = 0.0;
	for (int i = 0; i < lamp_n; i++) {
		vec3 d = lamps[i].xyz - p;
		float l = length(d);
		float k = clamp(1.0 - l / lamps[i].w, 0.0, 1.0);
		s += k * k * (0.25 + 0.75 * max(dot(n, d / max(l, 0.01)), 0.0));
	}
	return s / (1.0 + 0.3 * s);
}

void vertex() { op = VERTEX; on = NORMAL; }

void fragment() {
	vec3 nn = normalize(on);
	vec3 a = abs(nn);
	vec2 p = a.y > max(a.x, a.z) ? op.xz : (a.x > a.z ? op.zy : op.xy);
	vec2 px = fwidth(p);
	float g = dot(texture(grain, p * 0.7).rgb, vec3(0.4, 0.4, 0.2)) / 0.45;
	vec2 b = max(UV2, vec2(0.1));
	vec2 q = p / b;
	q.x += 0.5 * mod(floor(q.y), 2.0);
	vec2 d = (0.5 - abs(fract(q) - 0.5)) * b;
	float seed = h21(floor(q) + 9.0);
	vec2 cov = (1.0 - smoothstep(vec2(0.008), vec2(0.018) + px, d)) * min(vec2(1.0), 0.026 / max(px, vec2(0.026)));
	float joint = max(cov.x, cov.y);
	vec3 c = mix(clay, burnt, clamp(seed * 0.75 + (vn(p * 0.5) - 0.5) * 0.9, 0.0, 1.0)) * mix(1.0, g, 0.7);
	c = mix(c, mortar * 0.8, joint * 0.75);
	float wall = 1.0 - smoothstep(0.4, 0.7, a.y);
	c = mix(c, c * 0.45, wall * smoothstep(0.45, 0.85, vn(vec2(p.x * 1.1, p.y * 0.35) + 3.0)) * 0.7);
	float foot = (1.0 - smoothstep(-0.9, 0.6, op.y + (vn(p * 1.7) - 0.5) * 0.6)) * wall;
	c = mix(c, c * vec3(0.6, 0.55, 0.5), foot * 0.7);
	float mk = moss * (joint * 0.6 + smoothstep(0.55, 0.75, vn(p * 0.55 + 2.0) * 0.6 + vn(p * 5.0) * 0.4) * 0.85) * mix(0.75, 0.6, wall);
	vec3 mc = mix(vec3(0.03, 0.052, 0.013), vec3(0.085, 0.125, 0.03), vn(p * 23.0));
	c = mix(c, mc, clamp(mk, 0.0, 1.0));
	c *= mix(0.62, 1.0, COLOR.g);
	float h = -joint * 0.018 + (g - 1.0) * 0.01 + mk * vn(p * 24.0) * 0.012;
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL);
	vec3 r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(abs(det) * NORMAL - grad * (1.0 - smoothstep(12.0, 40.0, length(VERTEX))));
	ALBEDO = c;
	ROUGHNESS = 0.88;
	SPECULAR = 0.25;
	AO = COLOR.g;
	// Light thrown back by the warm ground, so nothing under the terraces is black by day.
	EMISSION = c * vec3(1.0, 0.84, 0.7) * mix(1.15 - 0.6 * nn.y, 0.12, night);
	if (night > 0.0) {
		EMISSION += (c + 0.008) * warm * lamplight(op, nn) * night * 4.2;
	}
}
