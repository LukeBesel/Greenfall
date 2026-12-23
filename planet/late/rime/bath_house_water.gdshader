shader_type spatial;
// [late works] Warm teal water, clear enough to see the tiles at its rim. UV in metres, UV2.x 1 at the rim,
// UV2.y how far the fall stirs it. By night lamps under the water light it from below.
render_mode blend_mix, depth_draw_opaque, specular_schlick_ggx, shadows_disabled;

uniform float night = 0.0;
uniform vec3 deep : source_color = vec3(0.02, 0.3, 0.31);
uniform vec3 shallow : source_color = vec3(0.33, 0.68, 0.6);

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }

float web(vec2 p, float t) {
	float a = vn(p * 1.7 + vec2(t * 0.11, t * 0.07));
	float b = vn(p * 2.1 - vec2(t * 0.08, t * 0.1) + 4.0);
	return smoothstep(0.16, 0.0, abs(a - b));
}

void fragment() {
	vec2 p = UV;
	float t = TIME;
	float stir = UV2.y;
	vec2 sl = (vec2(vn(p * 1.9 + t * 0.2), vn(p * 2.1 - t * 0.17 + 7.0)) - 0.5) * 0.09;
	sl += (vec2(vn(p * 5.0 + t * 0.9), vn(p * 5.4 - t * 0.8 + 3.0)) - 0.5) * (0.04 + 0.4 * stir);
	float rim = smoothstep(0.25, 1.0, UV2.x);
	float light = web(p + sl * 3.0, t);
	vec3 c = mix(deep, shallow, rim * 0.85 + 0.12 * vn(p * 0.8));
	c += shallow * light * 0.07;
	float foam = smoothstep(0.42, 0.75, stir * (0.5 + 0.9 * vn(p * 7.0 + vec2(0.0, -t * 0.9))));
	c = mix(c, vec3(0.86, 0.95, 0.95), foam * 0.8);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = c * 0.8;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(sl.x, 1.0, sl.y, 0.0)).xyz);
	ROUGHNESS = 0.07;
	SPECULAR = 0.55;
	EMISSION = c * mix(0.06, 0.62, night) + shallow * light * night * 0.06;
	ALPHA = clamp(mix(0.86, 0.5, rim) + fres * 0.4 + foam * 0.4, 0.0, 0.97);
}
