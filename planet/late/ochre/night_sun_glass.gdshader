shader_type spatial;
// [late] The warm glass of the Night Sun's shaft: reeded, honey-coloured sheets that hold the day's
// light. Drawn solid, with what stands behind worked out along the look ray: the bright column round
// the lift and the winding stair before it, so that the inside slides as Lumi walks past. By night the
// sheets glow, more towards the top, with a slow swell that climbs the tower. UV in metres.
render_mode cull_disabled;
uniform float night = 0.0;
uniform float y0 = 6.0;
uniform float y1 = 57.0;
uniform vec3 deep : source_color = vec3(0.13, 0.055, 0.025);
uniform vec3 honey : source_color = vec3(0.6, 0.29, 0.09);
uniform vec3 glow : source_color = vec3(1.0, 0.64, 0.3);
varying vec3 op;
varying vec3 cam;

float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	op = VERTEX;
	cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	float ang = floor((atan(op.x, op.z) + 3.14159) / 0.7854 + 0.5);
	float r = h21(vec2(ang, floor(UV.y / 1.15) + floor(op.y / 3.0) * 7.0));
	float h = clamp((op.y - y0) / (y1 - y0), 0.0, 1.0);
	float px = fwidth(UV.x);
	float reed = sin(UV.x * 70.0) * (1.0 - smoothstep(0.01, 0.035, px));
	vec3 n = normalize(NORMAL);
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 rd = normalize(op - cam);
	// How near the look ray passes the axis, and the stair where it meets the stair's round.
	vec2 d2 = normalize(rd.xz + 1e-5);
	float along = -dot(op.xz, d2);
	float miss = length(op.xz + d2 * along);
	float core = exp(-miss * miss * 0.42) * step(0.0, along);
	float stair = 0.0;
	if (miss < 2.4 && along > 0.0) {
		float t = along - sqrt(2.4 * 2.4 - miss * miss);
		vec3 q = op + rd * t / max(length(rd.xz), 0.05);
		float turn = fract(atan(q.x, q.z) / 6.28318 - (0.5 + (q.y - 6.6) / 0.22 * 17.0 / 360.0) + 0.06);
		stair = smoothstep(0.0, 0.02, turn) * (1.0 - smoothstep(0.075, 0.1, turn)) * step(0.0, t);
	}
	float inside = (0.34 + 0.66 * core) * (1.0 - 0.6 * stair);
	// What the outer face shows: the ground, a bright skyline, the blue above. Every sheet hangs a hair
	// differently, so the skyline breaks from pane to pane.
	float up = reflect(rd, wn).y + (r - 0.5) * 0.2;
	vec3 sky = mix(vec3(0.2, 0.11, 0.06), vec3(0.98, 0.76, 0.52), smoothstep(-0.05, 0.02, up));
	sky = mix(sky, vec3(0.3, 0.5, 0.8), smoothstep(0.04, 0.55, up));
	float f = 0.26 + 0.74 * pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 4.0);
	NORMAL = normalize(n + normalize(cross(n, vec3(0.0, 1.0, 0.0)) + 1e-4) * reed * 0.07);
	ALBEDO = mix(deep, honey, clamp(inside * (0.62 + 0.4 * r), 0.0, 1.0)) * (0.95 + 0.05 * reed) * (1.0 - f * 0.6);
	ROUGHNESS = 0.09;
	SPECULAR = 0.8;
	float swell = 0.88 + 0.12 * sin(op.y * 0.21 - TIME * 0.35 + ang * 0.8);
	float lit = mix(0.5, 1.12, h * h) * (0.42 + 0.72 * inside) * (0.86 + 0.26 * r) * swell * (0.94 + 0.1 * reed);
	EMISSION = glow * lit * mix(0.17, 1.0, night) + sky * f * mix(0.8, 0.02, night);
}
