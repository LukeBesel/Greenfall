shader_type spatial;
// [ochre-finish] The spring's stream in its channel (story/finish/ochre_finish_set.gd): water that
// has come `front` metres from the pool. UV.y is metres along the stream, UV.x across it,
// COLOR.r how steep the bed is (it runs white down the walls), COLOR.gb the sideways direction.
render_mode cull_disabled, depth_draw_never, shadows_disabled;  // drawn after the banks (render priority, set by the set)

uniform float front = 0.0;
uniform float time_s = 0.0;
uniform float wide = 1.0;  // far shots draw the thread a little wider so it does not break up
uniform vec3 deep : source_color = vec3(0.09, 0.3, 0.34);
uniform vec3 bright : source_color = vec3(0.36, 0.62, 0.66);

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }

uniform float fall_stand = 0.3;  // how far a fall's sheet stands off its wall, metres
uniform float end_m = 1.0e6;  // where the stream has become the pond
uniform float body_amount = 1.0;  // the small falls are thinner water
uniform float light = 1.0;  // how much day there is: white water does not shine at dusk
uniform vec3 sky_shine : source_color = vec3(0.0);  // the sky's colour on the level runs
uniform vec3 sun_glint : source_color = vec3(1.0, 0.93, 0.74);
uniform vec3 sun_b_glint : source_color = vec3(1.0, 0.62, 0.38);
varying float full;  // 0 where the water has only just come, 1 once the flow has thickened

void vertex() {
	vec2 side = COLOR.gb * 2.0 - 1.0;
	float steep = COLOR.r;
	full = smoothstep(0.0, 26.0, front - UV.y);
	// A fall starts as a narrow tongue and thickens into a sheet that stands off the wall.
	float w = wide * mix(1.0, mix(0.42, 1.0, full), smoothstep(0.1, 0.5, steep));
	float push = (UV.x - 0.5) * 2.0 * UV2.x * (w - 1.0);
	VERTEX += vec3(side.x, 0.0, side.y) * push + vec3(0.0, (wide - 1.0) * 0.25, 0.0);
	VERTEX += NORMAL * smoothstep(0.1, 0.5, steep) * fall_stand * mix(0.4, 1.0, full);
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
	// Down a wall: long falling strands, whiter at the sheet's edges and as the flow thickens.
	float strands = vn(vec2(UV.x * 9.0, s * 0.16 - time_s * 1.9)) * 0.6 + vn(vec2(UV.x * 21.0 + 3.0, s * 0.3 - time_s * 2.8)) * 0.4;
	float rim_w = 1.0 - smoothstep(0.0, 0.45, mid);
	float sheet = steep * (0.2 + 0.55 * strands * strands + 0.25 * rim_w) * mix(0.75, 1.15, full);
	float white = body_amount * clamp(sheet + steep * 0.3 * streak * streak + head * 0.45 + glints * 0.55, 0.0, 0.9);
	vec3 body = mix(deep, bright, 0.2 + 0.5 * streak) * mix(1.0, 0.72, smoothstep(0.35, 1.0, mid) * (1.0 - steep));
	ALBEDO = mix(body, vec3(0.9, 0.96, 1.0), white);
	// The two suns on the moving water: small sparks, white-gold and amber, on the level runs.
	float spark_a = smoothstep(0.86, 0.97, vn(vec2(UV.x * 17.0 + 1.7, s * 3.1 - time_s * run * 1.1)));
	float spark_b = smoothstep(0.88, 0.97, vn(vec2(UV.x * 15.0 + 8.3, s * 2.7 - time_s * run * 0.8 + 40.0)));
	float level = 1.0 - smoothstep(0.1, 0.5, steep);
	EMISSION = ALBEDO * (0.08 + (wide - 1.0) * 0.3) * light + sky_shine * there * mix(0.75, 0.4, steep) + (sun_glint * spark_a * 1.5 + sun_b_glint * spark_b * 1.0) * level * there * light;
	ROUGHNESS = mix(0.05, 0.3, white);
	SPECULAR = 0.75;
	ALPHA = there * edge * mix(0.82, 0.96, white) * body_amount * (1.0 - smoothstep(end_m - 3.0, end_m + 4.0, s));
}
