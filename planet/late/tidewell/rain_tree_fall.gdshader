shader_type spatial;
// [late] The Rain Tree's falling water (mesh: rain_tree_water.gd). The pattern lives in fall TIME, not in metres:
// what left the lip together stays together and is drawn out longer and faster as it drops, a smooth sheet at the
// lip, threads below it, loose drops and spray at the foot. Lit like a cloud of drops, not like a surface.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, diffuse_burley, specular_schlick_ggx;

uniform float night = 0.0;
uniform vec3 thin : source_color = vec3(0.42, 0.72, 0.74);
uniform vec3 white : source_color = vec3(0.93, 0.98, 1.0);
uniform vec3 glow : source_color = vec3(0.24, 0.80, 0.78);
uniform float pace = 0.62;   // a big thing seen from afar falls slowly

varying float mode;
varying vec2 extra;
varying float flank;

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }
// The same, gone to its mean where a cell is smaller than a pixel.
float vf(vec2 p, float px) { return mix(vn(p), 0.5, smoothstep(0.35, 1.1, px)); }

void vertex() {
	mode = UV2.x;
	extra = UV2;
	if (mode > 0.5 && mode < 1.5) {  // a jet turns its flat side to the eye
		vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 along = normalize(mat3(MODEL_MATRIX) * NORMAL);
		vec3 side = cross(along, CAMERA_POSITION_WORLD - p);
		flank = length(side) / max(distance(CAMERA_POSITION_WORLD, p), 0.01);
		p += side / max(length(side), 0.001) * UV.x * UV2.y;
		VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
	} else if (mode < 0.5) {  // the air moves a long curtain a little
		float d = UV.y;
		VERTEX += NORMAL * sin(TIME * 0.7 + UV.x * 0.5 + COLOR.g * 40.0 - sqrt(d) * 1.3) * 0.022 * d * smoothstep(0.0, 3.0, UV2.y);
	}
}

void fragment() {
	float full = COLOR.r;
	float own = COLOR.g * 71.0;
	float t = TIME * pace;
	float a = 0.0;
	float air = 1.0;
	float lit = 1.0;
	if (mode < 0.5) {
		float x = UV.x + own;
		float d = UV.y;
		float left = extra.y;
		float f = sqrt(d * 0.204 + 0.012) - t;
		float px = fwidth(UV.x);
		float py = fwidth(sqrt(d * 0.204 + 0.012));
		float x0 = x;
		float brk = smoothstep(0.2, mix(7.0, 2.2, COLOR.b), d);
		x += (vn(vec2(x * 1.3, f * 1.7)) - 0.5) * 0.25 * brk;
		float n0 = vf(vec2(x * 0.9, f * 0.9 + 3.0), px * 0.9);
		float n1 = vf(vec2(x * 4.0, f * 2.2), px * 4.0);
		float n2 = vf(vec2(x * 13.0, f * 5.0 + 9.0), max(px * 13.0, py * 5.0));
		float n3 = vf(vec2(x * 37.0, f * 15.0), max(px * 37.0, py * 15.0));
		// The lip is not even: some of its edge always sends more than the rest.
		float lip = vn(vec2(x0 * 0.75, 1.0)) * 0.6 + vn(vec2(x0 * 2.3, 5.0)) * 0.4;
		float w = n0 * 0.3 + n1 * 0.3 + n2 * 0.25 + n3 * 0.15 + (full - 1.0) * 0.6 + (lip - 0.52) * mix(0.3, 0.55, brk) - 0.025 * smoothstep(4.0, 16.0, d);
		float sheet = (0.34 + 0.3 * smoothstep(0.35, 0.7, n1)) * full * (1.0 - brk);
		float threads = smoothstep(mix(0.4, 0.44, brk), mix(0.68, 0.66, brk), w);
		float drops = smoothstep(0.52, 0.78, n3 * 0.6 + n2 * 0.4) * smoothstep(0.36, 0.5, w);
		a = max(sheet, threads * mix(0.72, 0.66, brk)) + drops * 0.3 * brk;
		a += (0.02 + 0.13 * n1) * full * brk * smoothstep(0.25, 0.7, lip);                                   // the fine spray between
		float foot = exp(-left * 0.8);
		a = mix(a, full * smoothstep(0.2, 0.6, lip) * (0.25 + 0.45 * vn(vec2(x * 2.2, f * 2.0))), foot * 0.6);
		a *= mix(mix(0.4, 0.1, COLOR.b), 1.0, smoothstep(0.0, 0.6, abs(dot(normalize(NORMAL), VIEW))));   // no hard line where it turns away
		air = clamp(mix(threads * 0.55, 0.9, brk) + drops * 0.3 + foot, 0.0, 1.0);
		lit = 0.32 + 0.8 * exp(-d * 0.28) + 0.75 * exp(-left * 0.22);
	} else if (mode < 1.5) {
		float s = UV.x;
		float f = UV.y - t;
		float k = COLOR.b;
		float n1 = vn(vec2(s * 1.6 + own, f * 7.0));
		float n2 = vn(vec2(s * 3.4 + own, f * 19.0));
		float core = 1.0 - smoothstep(mix(0.55, 0.1, k), 1.0, abs(s));
		a = core * full * smoothstep(0.1, 0.5, flank) * mix(0.85, smoothstep(0.3, 0.7, n1 * 0.55 + n2 * 0.45), smoothstep(0.1, 0.75, k));
		air = 0.45 + 0.55 * k;
		lit = 0.9;
	} else if (mode < 2.5) {
		vec2 p = vec2(UV.x * 1.4, UV.y) * 1.7 + own;
		float n = vn(p * 1.6 + vec2(UV.x * -t * 2.0, t * 0.3)) * 0.55 + vn(p * 4.1 - vec2(t * 1.3, 0.0)) * 0.45;
		float ring = 1.0 - smoothstep(0.1, 1.0, abs(UV.x));
		a = smoothstep(0.62 - 0.42 * ring, 0.86 - 0.3 * ring, n) * ring * full * 0.85;
		lit = 0.7;
	} else {
		float y = UV.y;
		float n = vn(vec2(UV.x * 1.6 + own, y * 1.4 - t * 1.1)) * 0.6 + vn(vec2(UV.x * 4.7 + own, y * 2.8 - t * 1.9)) * 0.4;
		a = smoothstep(0.15 + 0.5 * y, 0.9, n) * (1.0 - y) * (1.0 - y) * full * 0.9;
		lit = 0.9;
	}
	a = clamp(a, 0.0, 0.92);
	if (a < 0.004) { discard; }
	ALPHA = a;
	ALBEDO = mix(thin, white, air);
	ROUGHNESS = 0.35;
	SPECULAR = 0.25;
	NORMAL = normalize(mix(NORMAL * (FRONT_FACING ? 1.0 : 1.0), (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.75));
	EMISSION = glow * mix(vec3(1.0), vec3(1.25, 1.1, 1.12), air) * lit * night * 1.0;
}

void light() {
	// Drops scatter light every way, most of it onwards: a curtain against the sun is the brightest.
	float on = pow(max(dot(VIEW, -LIGHT), 0.0), 5.0);
	DIFFUSE_LIGHT += ATTENUATION * LIGHT_COLOR / PI * (0.42 + 0.9 * on) * (1.0 - 0.6 * night);
}
