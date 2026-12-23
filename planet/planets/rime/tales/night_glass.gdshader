shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_schlick_ggx;
// [planet-rime] Panes of the glasshouse and the frames (night_props.gd). `lit` 0: grown over with frost,
// nearly shut. 1: thawed clear, only the corners white, warm light behind. UV runs 0..1 over each pane.

instance uniform float lit = 0.0;
uniform vec3 frost : source_color = vec3(0.62, 0.78, 0.92);
uniform vec3 warm : source_color = vec3(1.0, 0.68, 0.36);

varying vec3 op;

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
	op = VERTEX;
}

void fragment() {
	vec2 q = vec2(op.x + op.z, op.y + op.x * 0.6);
	float big = vn(q * 1.7);
	float fern = vn(q * vec2(9.0, 4.0) + big * 3.0) * 0.6 + vn(q * 23.0) * 0.4;
	vec2 e = min(UV, 1.0 - UV);
	float rim = 1.0 - smoothstep(0.0, 0.3, min(e.x, e.y) + (fern - 0.5) * 0.16);
	float ice = smoothstep(0.0, 0.35, (1.0 - lit) * 1.5 - 0.1 - 0.45 * big + 0.1 * fern);
	ice = max(ice, rim * 0.5);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(vec3(0.05, 0.12, 0.15), frost * (0.62 + 0.5 * fern), ice);
	ROUGHNESS = mix(0.06, 0.75, ice);
	SPECULAR = 0.6;
	EMISSION = warm * lit * lit * (0.08 + 0.5 * ice);
	ALPHA = clamp(mix(0.14 + 0.5 * fres, 0.8 + 0.17 * fern, ice), 0.0, 0.97);
}
