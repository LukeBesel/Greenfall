shader_type spatial;
// White water where the calm sea meets what stands in it (sea_looks.gd): a thin line that laps at piles,
// hulls and rock, and a loose lace that drifts out from it and thins. Patches cut out of the sea's own
// surface, all in one mesh. UV = metres from the piece's middle, UV2 = its half size at the waterline,
// COLOR = r shape (0 rows of piles, 0.5 a hull, 1 a rock or a post), g cleaned, b its own seed, a pile rows / 16.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform float far_m = 48.0;  // gone past this from the camera
uniform vec3 light = vec3(1.0);  // unshaded: the hour's light (sea_looks.gd)

varying flat vec4 piece;
varying flat vec2 half_m;

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	piece = COLOR;
	half_m = UV2;
}

void fragment() {
	vec2 p = UV;
	float from_m;   // metres outside the piece's edge, negative inside
	float reach;    // how far the lace drifts out
	float line = 0.0;  // along a pier: the strand that gathers between its piles
	if (piece.r < 0.25) {
		float bays = max(round(piece.a * 16.0), 1.0);
		float step_m = 2.0 * half_m.y / bays;
		float k = clamp(round((p.y + half_m.y) / step_m), 0.0, bays);
		vec2 pile = vec2(abs(p.x) - half_m.x, p.y + half_m.y - k * step_m);
		from_m = length(pile) - (bays < 1.5 ? 0.34 : 0.11);
		reach = 0.75;
		line = smoothstep(0.32, 0.04, abs(abs(p.x) - half_m.x - 0.06)) * step(abs(p.y), half_m.y) * step(1.5, bays);
	} else if (piece.r < 0.75) {
		float corner = min(half_m.x, half_m.y) * 0.7;
		vec2 q = abs(p) - half_m + corner;
		from_m = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner;
		reach = 0.8;
	} else {
		from_m = (length(p / half_m) - 1.0) * min(half_m.x, half_m.y);
		reach = clamp(half_m.x * 0.45, 0.5, 2.0);
	}
	float beat = piece.b * 6.2831853;
	vec2 at = p + piece.b * 37.0;
	float lap = 0.5 + 0.5 * sin(TIME * 0.8 + beat + p.y * 0.35 + p.x * 0.2);
	float big = vnoise(at * 1.6 + vec2(TIME * 0.10, -TIME * 0.07));
	float fine = vnoise(at * 4.3 - vec2(TIME * 0.13, TIME * 0.05) + big * 1.5);
	float lace = smoothstep(0.38, 0.72, fine * 0.6 + big * 0.4);
	float out_m = max(from_m, 0.0) + (big - 0.5) * 0.12;
	float edge = smoothstep(0.05 + 0.13 * lap, 0.01, out_m) * (0.45 + 0.55 * lace);
	float apron = smoothstep(reach * (0.4 + 0.6 * lap), 0.0, out_m) * lace;
	float a = max(max(edge * 0.75, apron * 0.5), line * lace * (0.2 + 0.3 * lap));
	// Under a hull or between floats the lace does not go on: it is made at the edge.
	a *= piece.r < 0.75 ? smoothstep(-0.45, -0.1, from_m) : 1.0;
	a *= 1.0 - smoothstep(far_m * 0.7, far_m, length(VERTEX));
	ALBEDO = mix(vec3(0.31, 0.34, 0.33), vec3(0.8, 0.86, 0.85), piece.g) * light;  // as the open water's own foam
	ALPHA = clamp(a * mix(0.75, 1.0, piece.g), 0.0, 1.0);
}
