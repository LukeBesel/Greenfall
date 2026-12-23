shader_type spatial;
// [late works] Deep snow on the Warm House: soft wind relief, blue in the hollows. COLOR.r: the lip over the eaves,
// where the windows below warm it by night.
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float night = 0.0;
varying vec3 op;
varying vec3 on;

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }

void vertex() { op = VERTEX; on = NORMAL; }

void fragment() {
	vec2 p = op.xz;
	float tex = dot(texture(grain, p * 0.22).rgb, vec3(0.33));
	float tex2 = dot(texture(grain, p * 0.9 + 0.3).rgb, vec3(0.33));
	float wave = vn(p * vec2(0.7, 1.9)) * 0.6 + vn(p * vec2(2.3, 5.0)) * 0.4;
	float broad = vn(p * vec2(0.31, 0.8) + 4.0) * 0.6 + vn(p * vec2(0.8, 1.4) + 9.0) * 0.4;
	float h = broad * 0.34 + wave * 0.07 + (tex + tex2) * 0.05;
	vec3 c = mix(vec3(0.6, 0.72, 0.87), vec3(0.84, 0.9, 0.96), clamp(broad * 0.55 + wave * 0.3 - 0.05 + (tex - 0.5) * 1.2 + on.y * 0.3, 0.0, 1.0));
	c *= mix(0.8, 1.0, smoothstep(-0.4, 0.5, on.y));
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL);
	vec3 r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(abs(det) * NORMAL - grad * (1.0 - smoothstep(9.0, 42.0, length(VERTEX))));
	ALBEDO = c * 0.72;
	ROUGHNESS = 0.72;
	SPECULAR = 0.3;
	BACKLIGHT = vec3(0.1, 0.16, 0.22);
	EMISSION = night * (vec3(0.022, 0.034, 0.062) * c + vec3(1.0, 0.5, 0.2) * COLOR.r * 0.16);
}
