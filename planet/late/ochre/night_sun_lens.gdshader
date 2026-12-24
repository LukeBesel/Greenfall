shader_type spatial;
// [late] The great lens: amber glass cut like a lighthouse's. Eight panels between the cradle's arms, each a bull's
// eye with prism rings round it out to the seams, every ring in short facets that hang a hair differently. The cut
// is worked out for each point: it turns the surface (so rings and facets catch the light) and bends the look ray;
// how near that ray then passes to the middle says how much of the stored light it carries. Drawn solid.
render_mode cull_back;
uniform float night = 0.0;
uniform vec3 heart : source_color = vec3(1.0, 0.9, 0.66);
uniform vec3 gold : source_color = vec3(1.0, 0.72, 0.3);
uniform vec3 amber : source_color = vec3(1.0, 0.5, 0.13);
uniform vec3 size = vec3(5.5, 4.45, 5.5);
const float EYE = 0.17;    // radians: the bull's eye
const float RING = 0.098;  // and each ring round it
varying vec3 op;
varying vec3 cam;
varying vec3 on;

float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	op = VERTEX;
	on = NORMAL;
	cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	vec3 rd = normalize(op - cam);
	vec3 n = normalize(on);
	vec3 d = normalize(op / size);
	// The panel, its middle, and the way out from it along the glass.
	float turn = floor(atan(d.x, d.z) / 0.785398 + 0.5) * 0.785398;
	vec3 mid = vec3(sin(turn), 0.0, cos(turn));
	vec3 side = vec3(mid.z, 0.0, -mid.x);
	float rho = acos(clamp(dot(d, mid), -1.0, 1.0));
	vec3 away = normalize(d * dot(d, mid) - mid + 1e-5);
	vec3 along = normalize(cross(n, away));
	float k = (rho - EYE) / RING;
	float ring = floor(k);
	float fr = k - ring;
	float px = length(fwidth(op)) / (RING * 5.0);           // rings to a pixel: from afar the cut melts away
	float fine = 1.0 - smoothstep(0.22, 0.6, px);
	float cut = step(0.0, k);
	float phi = atan(d.y, dot(d, side)) / 6.28318 + 0.5;
	float parts = 8.0 + max(ring, 0.0) * 4.0;
	float seg = floor(phi * parts);
	float r = h21(vec2(seg, ring + turn * 7.0));
	float r1 = h21(vec2(seg + 31.0, ring + turn * 3.0));
	// Saw teeth: each ring's face leans back to the middle of its panel and is a little hollow.
	float lean = mix(rho * 1.1, (fr - 0.5) * 0.42 - 0.2 - 0.12 * min(ring, 5.0) * 0.4, cut);
	vec3 nn = normalize(n + (away * (lean + (r - 0.5) * 0.12 * cut) + along * (r1 - 0.5) * 0.16 * cut) * fine);
	float fs = abs(fract(phi * parts) - 0.5) * 2.0;
	float pxs = px * RING * parts / max(6.28318 * sin(rho), 0.1);
	float groove = cut * (1.0 - smoothstep(0.05, 0.1 + px, min(fr, 1.0 - fr))) * fine;
	float joint = cut * smoothstep(0.94 - pxs * 2.0, 0.97, fs) * (1.0 - smoothstep(0.1, 0.35, pxs)) * fine;
	float bevel = cut * smoothstep(0.7, 0.86, fr) * (1.0 - smoothstep(0.86, 0.95, fr)) * fine;

	vec3 r2 = refract(rd, nn, 0.72);
	vec3 q = op / size;
	vec3 e = normalize(r2 / size);
	float t = max(dot(-q, e), 0.0);
	float miss = length(q + e * t);
	float core = exp(-miss * miss * 6.0);
	float body = 1.0 - smoothstep(0.1, 1.0, miss);
	float f = pow(1.0 - clamp(dot(nn, -rd), 0.0, 1.0), 4.0);
	// By day: the land upside down behind five metres of amber, deep where the way through is long.
	vec3 land = mix(vec3(0.75, 0.42, 0.22), vec3(1.0, 0.86, 0.64), smoothstep(-0.5, 0.0, -q.y - r2.y * 0.4));
	land = mix(land, vec3(0.75, 0.85, 1.0), smoothstep(0.05, 0.6, -q.y - r2.y * 0.4));
	vec3 through = land * exp(-vec3(0.22, 0.72, 3.4) * (0.4 + 1.0 * t));
	vec3 rf = reflect(rd, nn);
	vec3 sky = mix(vec3(0.5, 0.27, 0.13), vec3(1.0, 0.84, 0.62), smoothstep(-0.12, 0.03, rf.y));
	sky = mix(sky, vec3(0.42, 0.6, 0.88), smoothstep(0.12, 0.65, rf.y));
	vec3 day = through * 0.62 + vec3(1.0, 0.5, 0.08) * core * 0.4 + vec3(1.0, 0.66, 0.26) * bevel * 0.55;
	day = mix(day * (1.0 - 0.7 * groove - 0.35 * joint), sky, 0.1 + 0.6 * f);
	// By night: a white-gold heart that every ring throws out again.
	vec3 lit = heart * core * core * 3.6 + gold * body * 0.95 + mix(amber, gold, 0.35) * 0.62 + heart * bevel * (0.35 + 0.9 * body);
	lit *= 1.0 - 0.5 * groove - 0.24 * joint;
	ALBEDO = vec3(0.16, 0.075, 0.012) * (1.0 - night);
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(nn, 0.0)).xyz);
	ROUGHNESS = 0.1;
	SPECULAR = mix(0.9, 0.2, night);
	EMISSION = mix(day, lit, night);
}
