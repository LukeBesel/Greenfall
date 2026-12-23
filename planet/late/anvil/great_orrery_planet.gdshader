shader_type spatial;
// [late] The orrery's planets: cast iron balls with enamel fired between raised iron lines. UV holds two
// fields baked into the casting (great_orrery_planets.gd), which also shaped its relief; the ice and the
// cracks are worked out here. By night each ball is lit from within, like a lamp of thick coloured glass.
render_mode diffuse_burley, specular_schlick_ggx;

uniform int kind = 0;               // 0 Verdance, 1 Ochre, 2 Tidewell, 3 Rime, 4 Anvil
uniform float night = 0.0;
uniform float gain = 1.0;
uniform float radius = 3.0;

const vec3 IRON = vec3(0.03, 0.028, 0.028);

varying vec3 op;
varying vec3 on;

vec3 h33(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

float h31(vec3 p) { return h33(p).x; }

float n3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// Distance to the nearest border between plates, the plate's number, and the way across the border.
vec4 plates(vec3 x, out float id) {
	vec3 c = floor(x);
	vec3 a = vec3(0.0);
	vec3 b = vec3(0.0);
	float da = 9.0;
	float db = 9.0;
	id = 0.0;
	for (int k = 0; k < 27; k++) {
		vec3 g = c + vec3(float(k % 3), float((k / 3) % 3), float(k / 9)) - 1.0;
		vec3 h = h33(g + 40.0);
		vec3 p = g + 0.12 + 0.76 * h - x;
		float d = dot(p, p);
		if (d < da) {
			db = da;
			b = a;
			da = d;
			a = p;
			id = h.y;
		} else if (d < db) {
			db = d;
			b = p;
		}
	}
	vec3 w = normalize(b - a);
	return vec4(w, dot(0.5 * (a + b), w));
}

float line(float v, float at, float w) {
	float px = fwidth(v);
	return (1.0 - smoothstep(w, w + px + 0.004, abs(v - at))) * clamp(w * 2.5 / max(px, 0.0001), 0.35, 1.0);
}

void vertex() {
	op = normalize(VERTEX);
	on = NORMAL;
}

void fragment() {
	vec3 n = normalize(on);
	vec3 p = op;
	float a = UV.x;
	float b = UV.y;
	float fine = n3(p * 9.0);
	float cl = 0.0;                 // raised iron between the enamels
	vec3 col;
	vec3 hot = vec3(0.0);
	float glass = 1.0;              // how much light comes through at night
	if (kind == 0) {
		vec3 lake = vec3(0.03, 0.24, 0.34);
		col = a < -0.42 ? lake : (a < 0.1 ? vec3(0.21, 0.44, 0.09) : (a < 0.36 ? vec3(0.075, 0.29, 0.07) : vec3(0.03, 0.16, 0.06)));
		float riv = abs(b);
		if (riv < 0.075 && a > -0.42) {
			col = vec3(0.05, 0.4, 0.55);
			cl = line(riv, 0.075, 0.012);
		} else {
			cl = max(max(line(a, -0.42, 0.014), line(a, 0.1, 0.012)), max(line(a, 0.36, 0.012), a > -0.42 ? line(riv, 0.075, 0.012) : 0.0));
		}
	} else if (kind == 1) {
		col = a < -0.35 ? vec3(0.33, 0.085, 0.05) : (a < -0.05 ? vec3(0.46, 0.15, 0.075) : (a < 0.28 ? vec3(0.52, 0.255, 0.125) : vec3(0.64, 0.45, 0.28)));
		cl = max(max(line(a, -0.35, 0.02), line(a, -0.05, 0.02)), line(a, 0.28, 0.02));
		if (b > 0.42) {
			col = b > 0.55 ? vec3(0.16, 0.035, 0.05) : vec3(0.36, 0.06, 0.04);
			cl = 0.0;
		}
		cl = max(cl, max(line(b, 0.42, 0.014), line(b, 0.55, 0.012)));
	} else if (kind == 2) {
		col = b < -0.2 ? vec3(0.008, 0.05, 0.16) : (b < 0.0 ? vec3(0.01, 0.1, 0.26) : (b < 0.2 ? vec3(0.012, 0.17, 0.33) : vec3(0.03, 0.29, 0.42)));
		cl = max(max(line(b, -0.2, 0.01), line(b, 0.0, 0.01)), line(b, 0.2, 0.01));
		if (a > 0.34) {
			col = a > 0.68 ? vec3(0.1, 0.3, 0.1) : (a > 0.54 ? vec3(0.72, 0.58, 0.34) : vec3(0.08, 0.52, 0.5));
			cl = 0.0;
		}
		cl = max(cl, max(line(a, 0.34, 0.014), max(line(a, 0.54, 0.012), line(a, 0.68, 0.012))));
	} else {
		float id;
		vec4 e = plates(p * (kind == 3 ? 1.75 : 1.85) + (n3(p * 5.0) - 0.5) * 0.35, id);
		float w = kind == 3 ? 0.032 : 0.034;
		float px = fwidth(e.w) + 0.004;
		float gap = 1.0 - smoothstep(w, w + px, e.w);
		float lip = (1.0 - smoothstep(w + 0.05, w + 0.09, e.w)) * (1.0 - gap);
		n = normalize(n + (e.xyz - p * dot(e.xyz, p)) * lip * 0.55);
		if (kind == 3) {
			col = id < 0.3 ? vec3(0.3, 0.55, 0.76) : (id < 0.55 ? vec3(0.52, 0.72, 0.86) : vec3(0.8, 0.88, 0.94));
			col = mix(col, vec3(0.86, 0.92, 0.97), smoothstep(0.62, 0.8, abs(p.y) + (fine - 0.5) * 0.12));
			col = mix(col, vec3(0.05, 0.24, 0.46), gap);
			hot = vec3(0.1, 0.5, 0.95) * gap * 0.25;
			glass = mix(0.4, 1.5, gap);
		} else {
			col = mix(vec3(0.045, 0.04, 0.042), vec3(0.2, 0.065, 0.035), smoothstep(0.62, 0.72, id));
			col *= 0.8 + 0.5 * fine;
			col = mix(col, vec3(0.4, 0.08, 0.02), gap);
			hot = mix(vec3(1.0, 0.2, 0.03), vec3(1.0, 0.55, 0.16), smoothstep(0.03, 0.0, e.w)) * gap * mix(1.2, 0.95, night);
			hot += vec3(1.0, 0.22, 0.04) * exp(-e.w * 7.0) * (1.0 - gap) * mix(0.05, 0.3, night);
			glass = 0.6;
		}
	}
	col *= 0.86 + 0.28 * fine;
	// The six cast segments: a fine dark seam between them.
	float ang = atan(p.x, p.z) / 1.0471976;
	float sd = (0.5 - abs(fract(ang) - 0.5)) * 1.0471976 * length(p.xz) * radius;
	float spx = fwidth(sd);
	float seam = (1.0 - smoothstep(0.02, 0.03 + min(spx, 0.2), sd)) * (1.0 - smoothstep(0.03, 0.12, spx));
	col = mix(col, IRON, max(cl, seam));
	float f = 1.0 - clamp(dot(normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz), VIEW), 0.0, 1.0);
	float solid = max(cl, seam);
	ALBEDO = col;
	METALLIC = solid * 0.6;
	ROUGHNESS = mix(kind == 4 ? 0.42 : 0.16 + 0.1 * fine, 0.5, solid);
	SPECULAR = 0.55;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	vec3 through = col * glass * (1.0 - solid) * (1.35 - 0.95 * f * f) * (0.8 + 0.4 * n3(p * 3.0));
	EMISSION = hot * mix(1.0, gain, night) + through * night * gain * (kind == 1 ? 1.6 : 1.1) + vec3(1.0, 0.62, 0.38) * pow(f, 3.5) * 0.12 * (1.0 - night) + col * (1.0 - solid) * (1.0 - night) * vec3(0.17, 0.15, 0.14) * (kind == 4 ? 0.5 : 1.0);
}
