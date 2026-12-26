shader_type spatial;
// The dot over a robot (BotSign): a smoky glass lens in a thin ring, on a card that faces the camera. The card is
// clear at its rim (alpha 0 from r = 1), so its square never shows.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;

const float GAIN = 1.2;       // the game's tone curve takes this much off an unlit colour

uniform vec4 tint : source_color = vec4(0.475, 0.914, 0.969, 1.0);
uniform vec4 glass : source_color = vec4(0.012, 0.045, 0.065, 0.62);
uniform int heart = 0;       // the light in the lens: 0 round, 1 square, 2 diamond, 3 triangle, 4 drop, 5 bar, 6 cross
uniform float turn = 0.0;    // radians the ring has turned
uniform float open = 0.0;    // 0: a closed ring, 1: three arcs
uniform float level = 1.0;   // how bright its lines are
uniform float core = 1.0;    // how bright the light in the lens is
uniform float mark = 0.0;    // 1: the lens is filled and holds a dark exclamation mark

void vertex() {
	mat4 m = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	float big = length(MODEL_MATRIX[0].xyz);
	m[0] *= big;
	m[1] *= big;
	MODELVIEW_MATRIX = VIEW_MATRIX * m;
}

float line(float d, float w, float px) {
	return 1.0 - smoothstep(w - px, w + px, abs(d));
}

float box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

float triangle(vec2 p, float r) {
	p.x = abs(p.x);
	return max(p.x * 0.866 + p.y * 0.5, -p.y) - r * 0.5;
}

float shape(vec2 p) {
	if (heart == 1) return box(p, vec2(0.18), 0.03);
	if (heart == 2) return (abs(p.x) + abs(p.y) - 0.27) * 0.707;
	if (heart == 3) return triangle(p + vec2(0.0, 0.05), 0.30);
	if (heart == 4) return min(length(p + vec2(0.0, 0.06)) - 0.17, triangle(p - vec2(0.0, 0.08), 0.23));
	if (heart == 5) return box(p, vec2(0.27, 0.10), 0.09);
	if (heart == 6) return min(box(p, vec2(0.23, 0.075), 0.02), box(p, vec2(0.075, 0.23), 0.02));
	return length(p) - 0.19;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	p.y = -p.y;
	float px = fwidth(p.x) * 0.75 + 0.004;
	float r = length(p);
	float arc = abs(fract((atan(p.y, p.x) + turn) / 2.0943951) - 0.5) * 2.0;  // 1 in the gaps between the arcs
	float gap = smoothstep(0.80 - px, 0.80 + px, arc) * open;
	float ring = line(r - 0.72, 0.055, px) * (1.0 - gap);
	float inner = line(r - 0.54, 0.012, px) * 0.35;
	float lens = 1.0 - smoothstep(0.72 - px, 0.72 + px, r);
	float shine = lens * smoothstep(0.50, 0.0, length(p - vec2(-0.18, 0.26))) * 0.14 * (1.0 - mark);
	// Small on the screen, thin lines would drown in the dark glass: the light grows into the lens instead.
	float far = smoothstep(0.04, 0.11, px);
	float light = max(1.0 - smoothstep(-px, px, shape(p)), far * (1.0 - smoothstep(0.52 - px, 0.52 + px, r))) * core * (1.0 - mark);
	float bang = 1.0 - smoothstep(-px, px, box(p - vec2(0.0, 0.14), vec2(0.12, 0.31), 0.09));
	bang = max(bang, 1.0 - smoothstep(0.135 - px, 0.135 + px, length(p - vec2(0.0, -0.38))));
	float a = clamp(max(max(ring, inner) * level, light) + shine, 0.0, 1.0);
	a = mix(a, max(ring, lens * (1.0 - bang)), mark);
	float under = lens * mix(glass.a * (1.0 - 0.5 * far), 1.0, mark * bang);
	float glow = (exp(-abs(r - 0.72) * 11.0) * 0.18 * level + exp(-r * 5.0) * 0.30 * core * (1.0 - mark)) * (1.0 - smoothstep(0.85, 1.0, r));
	float alpha = a + (1.0 - a) * under;
	vec3 col = tint.rgb * a + glass.rgb * under * (1.0 - a);
	float h = glow * (1.0 - alpha);
	ALBEDO = (col + tint.rgb * h) / max(alpha + h, 0.001) * GAIN;
	// Whatever is drawn above, nothing is left at the rim of the card.
	ALPHA = clamp(alpha + h, 0.0, 1.0) * (1.0 - smoothstep(0.90, 1.0, r));
}
