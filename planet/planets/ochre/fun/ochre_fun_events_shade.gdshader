shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// A shadow with nobody in it (ochre_fun_events_shade.gd): Lumi's outline in soft dark on the sand.
// UV.x 0..1 across, UV.y 0 at the feet .. 1 at the end of the head. A plain box shape for robots.

uniform float dark = 0.0;    // how strong
uniform float arm = 0.0;     // 0 down .. 1 straight up
uniform float bob = 0.0;     // a small lean, as it trots
uniform float robot = 0.0;
uniform vec3 tone : source_color = vec3(0.13, 0.07, 0.1);

float box(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

float limb(vec2 p, vec2 a, vec2 b, float r) {
	vec2 ab = b - a;
	return length(p - a - ab * clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0)) - r;
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * 1.5, UV.y * 1.45);
	p.x -= bob * 0.1 * p.y;
	float body = box(p - vec2(0.0, 0.4), vec2(0.27, 0.27), 0.16);
	float head = box(p - vec2(0.0, 0.8), vec2(0.23, 0.17), 0.13);
	float d = min(body, head);
	d = min(d, limb(p, vec2(0.0, 0.95), vec2(0.0, 1.05), 0.025));
	d = min(d, length(p - vec2(0.0, 1.09)) - 0.05);
	d = min(d, limb(p, vec2(0.0, 0.04), vec2(0.0, 0.14), 0.12));
	d = min(d, limb(p, vec2(-0.29, 0.5), vec2(-0.38, 0.26), 0.055));
	float a = mix(-1.1, 1.25, arm);
	vec2 shoulder = vec2(0.29, 0.52);
	vec2 elbow = shoulder + vec2(cos(a * 0.6), sin(a * 0.6)) * 0.16;
	vec2 hand = elbow + vec2(cos(a), sin(a)) * 0.24;
	d = min(d, limb(p, shoulder, elbow, 0.05));
	d = min(d, limb(p, elbow, hand, 0.045));
	d = min(d, length(p - hand) - 0.075);
	d = mix(d, box(p - vec2(0.0, 0.45), vec2(0.4, 0.42), 0.16), robot);
	// A shadow is sharp at the feet and soft at its far end.
	float soft = mix(0.02, 0.07, UV.y);
	ALBEDO = tone;
	ALPHA = (1.0 - smoothstep(-soft, soft, d)) * dark;
}
