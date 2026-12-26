shader_type spatial;
// The sea at the beach of the small turtles: long slow waves with a little living light in their crests.
// The sheet moves up and down on the slope of the beach, so its edge runs up the sand and slides back.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://art/shaders/vision_noise.gdshaderinc"
#include "res://art/shaders/visions/tidewell_turtles_night.gdshaderinc"
uniform vec3 deep : source_color = vec3(0.05, 0.14, 0.19);
uniform vec3 life : source_color = vec3(0.24, 0.9, 0.82);
varying vec3 wp;
varying vec3 world;

float level(vec2 p) {
	vec2 c = crest(p.x);
	float o = p.y - c.x;
	float w = o > 0.0 ? 0.42 : 1.1;  // steeper towards the beach
	float high = 0.15 * smoothstep(0.12, 0.6, c.y) * (1.0 - smoothstep(0.84, 1.0, c.y));
	float far = (1.0 - smoothstep(-14.0, -7.0, p.y)) * (1.0 - smoothstep(60.0, 200.0, -p.y));
	return swash(p.x) * smoothstep(-9.0, -4.0, p.y) + high * exp(-o * o / (w * w))
		+ 0.035 * far * (sin(p.y * 0.9 - now * 1.1 + 0.8 * sin(p.x * 0.2)) + 0.6 * sin(p.x * 0.5 + p.y * 0.37 - now * 0.7));
}

void vertex() {
	VERTEX.y = level(VERTEX.xz);
	wp = VERTEX;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float ripple(vec2 p) {
	return vn2(p * vec2(0.9, 1.7) + now * vec2(0.12, 0.3)) + 0.45 * vn2(p * vec2(2.7, 4.6) - now * vec2(0.3, 0.42));
}

void fragment() {
	vec3 to = world - CAMERA_POSITION_WORLD;
	float dist = length(to);
	vec3 v = to / dist;
	vec2 p = wp.xz;
	float d = level(p) - shore(p);
	float h = ripple(p);
	vec2 g = vec2(ripple(p + vec2(0.2, 0.0)) - h, ripple(p + vec2(0.0, 0.2)) - h) / (1.0 + dist * 0.03);
	float l = level(p);
	vec2 slope = vec2(level(p + vec2(0.06, 0.0)) - l, level(p + vec2(0.0, 0.06)) - l) / 0.06;
	vec3 n = normalize(vec3(-slope.x - g.x * 0.35, 1.0, -slope.y - g.y * 0.35));
	vec3 r = reflect(v, n);
	r.y = abs(r.y) + 0.012;
	float f = 0.04 + 0.96 * pow(1.0 - clamp(dot(-v, n), 0.0, 1.0), 4.0);
	vec3 c = mix(deep, night(normalize(r), 0.0), f);
	c += moon_col * moon_path(v, g, 0.055) * (0.2 + 1.5 * smoothstep(0.0, 0.22, abs(g.y) + abs(slope.y) * 0.4)) * 0.85;

	// Foam: at the edge that runs up, a thin lace it leaves behind, and the crest as it falls over.
	float went = beat(p.x).y;
	vec2 w = crest(p.x);
	float lace = smoothstep(0.36, 0.72, vn2(p * 8.0 + vec2(0.0, now * 0.1)) * 0.6 + vn2(p * 21.0) * 0.4);
	float edge = smoothstep(0.0, 0.004, d) * (1.0 - smoothstep(0.008, 0.035, d));
	float left_ = smoothstep(0.0, 0.01, d) * (1.0 - smoothstep(0.03, 0.09, d)) * lace * smoothstep(0.25, 0.4, went) * (1.0 - smoothstep(0.7, 1.0, went));
	float o = p.y - w.x;
	float fall = exp(-(o - 0.1) * (o - 0.1) / 0.09) * smoothstep(0.62, 0.86, w.y) * (1.0 - smoothstep(0.95, 1.0, w.y));
	float foam = clamp(edge * (0.45 + 0.55 * lace) + left_ * 0.5 + fall * (0.3 + 0.7 * lace), 0.0, 1.0);
	c = mix(c, vec3(0.42, 0.52, 0.62) * (0.4 + 0.6 * moon), foam * 0.85);
	float glow = exp(-o * o / 0.2) * smoothstep(0.25, 0.75, w.y) * (1.0 - smoothstep(0.93, 1.0, w.y)) * (0.45 + 0.55 * vn2(p * 2.6)) * 0.5 + edge * 0.3;
	c += life * glow;
	ALBEDO = c;
	ALPHA = clamp(smoothstep(0.0, 0.03, d) * 0.5 + smoothstep(0.03, 0.3, d) * 0.5 + foam * 0.6, 0.0, 1.0) * step(0.0, d);
}
