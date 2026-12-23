shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform, shadows_disabled, depth_draw_never;
// Verdance's things on the wind with a drawn outline: dandelion seeds, petals, scraps of paper and
// dry leaves. Placed and moved as in weather_drift.gdshader (a box that wraps round the camera, one
// draw); only the shapes are its own. Far off, where an outline can't show, a piece is a soft dot.

uniform vec3 box = vec3(12.0, 6.0, 12.0);
uniform vec3 travel = vec3(0.0);
uniform vec3 anchor = vec3(0.0);
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform float size = 0.08;
uniform float sway = 0.4;
uniform float sway_speed = 0.8;
uniform float shape = 0.0;          // 0 dandelion seed, 1 petal, 2 paper scrap or dry leaf
uniform float alpha : hint_range(0.0, 1.0) = 0.8;
uniform vec3 tint = vec3(1.0);
uniform vec3 tint_b = vec3(1.0);    // scraps: tint is the paper, tint_b the leaves
uniform float glint = 0.0;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_tint = vec3(1.0, 0.8, 0.5);
uniform float clock = 0.0;

varying flat vec4 paint;
varying flat vec3 form;  // two random numbers, and how much of the outline can be seen

void vertex() {
	vec4 seed = INSTANCE_CUSTOM;
	vec3 full = box * 2.0;
	float ph = seed.x * 43.0 + seed.y * 91.0;
	float t = clock * sway_speed * (0.7 + 0.6 * seed.z);
	vec3 wander = vec3(sin(t + ph), 0.45 * sin(t * 1.3 + ph * 1.7), cos(t * 0.8 + ph * 0.6)) * sway;
	vec3 p = mod(seed.xyz * full + travel * (0.75 + 0.5 * seed.w) + wander - anchor, full) - box;
	vec3 edge = abs(p) / box;
	float rim = 1.0 - smoothstep(0.72, 1.0, max(max(edge.x, edge.z), edge.y));
	vec3 eye = (MODELVIEW_MATRIX * vec4(p, 1.0)).xyz;
	float depth = max(-eye.z, 0.01);
	float s = size * mix(0.6, 1.2, seed.w);
	float px = 2.0 * depth / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float drawn = max(s, px * 2.0);
	float turn = t * 1.1 + ph;
	float open = 1.0;
	if (shape < 0.5) {
		turn = 0.45 * sin(t * 0.9 + ph);  // a seed hangs under its tuft and rocks
	} else {
		open = 0.3 + 0.7 * abs(sin(t * 0.9 + ph * 2.0));  // a flat thing shows its face, then its edge
	}
	vec2 c = vec2(VERTEX.x, VERTEX.y * open) * drawn;
	c = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * c;
	VERTEX = eye + vec3(c, 0.0);

	float on = smoothstep(0.0, 0.3, strength * 1.3 - seed.z);
	float back = pow(clamp(dot(normalize(eye), (VIEW_MATRIX * vec4(sun_dir, 0.0)).xyz), 0.0, 1.0), 6.0) * glint;
	vec3 col = shape > 1.5 ? (seed.y > 0.6 ? tint : tint_b * (0.8 + 0.5 * seed.x)) : mix(tint, tint_b, seed.y);
	paint = vec4(col * mix(0.78, 1.0, open) + sun_tint * back, alpha * rim * smoothstep(1.2, 3.0, -eye.z) * on * min(1.0, s / drawn) * (1.0 + back));
	form = vec3(seed.x, seed.y, smoothstep(5.0, 14.0, drawn / px));
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;  // y down
	float dot_a = 0.75 * (1.0 - smoothstep(0.05, 0.5, dot(q, q)));
	float a = 0.0;
	vec3 col = paint.rgb;
	if (shape < 0.5) {
		vec2 h = q - vec2(0.0, 0.1);  // hairs fan up from the stalk
		float r = length(h);
		float ang = atan(h.x, -h.y);
		float fan = 1.0 - smoothstep(1.2, 1.7, abs(ang));
		float hair = 0.35 + 0.65 * smoothstep(0.35, 0.9, abs(cos(ang * 6.5)));
		a = fan * hair * (1.0 - smoothstep(0.55, 0.95, r)) * (0.35 + 0.65 * smoothstep(0.1, 0.7, r));
		float stalk = (1.0 - smoothstep(0.03, 0.09, abs(q.x))) * step(0.05, q.y) * (1.0 - smoothstep(0.75, 0.85, q.y));
		float grain = 1.0 - smoothstep(0.6, 1.0, length((q - vec2(0.0, 0.78)) / vec2(0.09, 0.2)));
		a = max(a, max(stalk * 0.6, grain));
		col = mix(col, col * vec3(0.5, 0.38, 0.26), grain);
	} else if (shape < 1.5) {
		float w = 0.62 * sqrt(clamp(1.0 - q.x * q.x, 0.0, 1.0)) * mix(0.45, 1.0, q.x * 0.5 + 0.5);  // narrow at the foot
		float tip = 0.86 - 0.12 * (1.0 - smoothstep(0.0, 0.25, abs(q.y)));  // a small notch
		a = (1.0 - smoothstep(w - 0.12, w, abs(q.y))) * (1.0 - smoothstep(tip - 0.1, tip, q.x));
		col *= mix(0.84, 1.04, smoothstep(-0.8, 0.5, q.x)) * (0.94 + 0.06 * smoothstep(0.0, 0.3, abs(q.y)));
	} else if (form.y > 0.6) {  // a torn piece of paper: four uneven sides and a fold
		float side = max(max(q.x + q.y * (form.x - 0.5) * 0.5, -q.x * 0.9 + q.y * 0.25), max(q.y * 1.25 - q.x * 0.2, -q.y * (1.1 + form.x * 0.5)));
		a = 1.0 - smoothstep(0.66, 0.76, side + 0.04 * sin(q.x * 11.0 + form.x * 20.0));
		col *= q.x + q.y * 0.4 > 0.1 ? 1.0 : 0.82;
	} else {  // a dry leaf: pointed at both ends, a darker rib
		float w = 0.5 * (1.0 - q.x * q.x) * (1.0 + 0.25 * q.x);
		a = 1.0 - smoothstep(w - 0.08, w, abs(q.y + 0.12 * q.x * q.x));
		col *= 0.72 + 0.28 * smoothstep(0.0, 0.1, abs(q.y + 0.12 * q.x * q.x));
	}
	ALBEDO = col;
	ALPHA = clamp(paint.a * mix(dot_a, a, form.z), 0.0, 1.0);
}
