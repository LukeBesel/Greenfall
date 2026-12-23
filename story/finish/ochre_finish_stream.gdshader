shader_type spatial;
// [ochre-finish] The spring's stream in its channel (story/finish/ochre_finish_set.gd): water that
// has come `front` metres from the pool. UV.y is metres along the stream, UV.x across it,
// COLOR.r how steep the bed is (it runs white down the walls), COLOR.gb the sideways direction.
render_mode cull_disabled, depth_draw_never, shadows_disabled;  // drawn after the banks (render priority, set by the set)

uniform float front = 0.0;
uniform float time_s = 0.0;
uniform float wide = 1.0;  // far shots draw the thread a little wider so it does not break up
uniform vec3 deep : source_color = vec3(0.02, 0.19, 0.4);
uniform vec3 bright : source_color = vec3(0.14, 0.5, 0.78);

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }

void vertex() {
	vec2 side = COLOR.gb * 2.0 - 1.0;
	float push = (UV.x - 0.5) * 2.0 * UV2.x * (wide - 1.0);
	VERTEX += vec3(side.x, 0.0, side.y) * push + vec3(0.0, (wide - 1.0) * 0.25, 0.0);
}

void fragment() {
	float s = UV.y;
	float steep = COLOR.r;
	float behind = front - s;
	float there = smoothstep(0.0, 2.5, behind);
	float head = there * (1.0 - smoothstep(1.0, 9.0, behind));
	float edge = smoothstep(0.0, 0.22, UV.x) * smoothstep(1.0, 0.78, UV.x);
	float run = mix(1.6, 5.5, steep);
	float streak = vn(vec2(UV.x * 5.0, s * mix(0.9, 0.35, steep) - time_s * run));
	float fine = vn(vec2(UV.x * 13.0, s * 2.2 - time_s * run * 1.4));
	float mid = 1.0 - abs(UV.x - 0.5) * 2.0;
	float glints = smoothstep(0.7, 0.92, fine) * (0.25 + 0.75 * streak);
	float white = clamp(steep * (0.12 + 0.5 * streak * streak) + head * 0.45 + glints * 0.55, 0.0, 0.85);
	vec3 body = mix(deep, bright, 0.2 + 0.5 * streak) * mix(1.0, 0.72, smoothstep(0.35, 1.0, mid) * (1.0 - steep));
	ALBEDO = mix(body, vec3(0.9, 0.96, 1.0), white);
	EMISSION = ALBEDO * (0.08 + (wide - 1.0) * 0.3);
	ROUGHNESS = mix(0.05, 0.3, white);
	SPECULAR = 0.75;
	ALPHA = there * edge * mix(0.82, 0.96, white);
}
