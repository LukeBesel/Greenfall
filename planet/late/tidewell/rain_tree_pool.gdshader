shader_type spatial;
// [late] The Rain Tree's lying water: the basin and, where COLOR.r is 1, the
// channel of the spiral (UV: across 0 to 1, metres along, running to larger ones). Opaque: the tiles of sea
// glass on its bed are drawn into it, seen through the ripples.
render_mode specular_schlick_ggx, shadows_disabled;

uniform float night = 0.0;
uniform float rings = 1.0;     // how much rain falls in it
uniform vec3 deep : source_color = vec3(0.02, 0.27, 0.32);
uniform vec3 shoal : source_color = vec3(0.30, 0.68, 0.62);
uniform vec3 glow : source_color = vec3(0.07, 0.56, 0.56);

varying float kind;
varying vec2 flat_p;

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }

// Slow rings from drops: slope of one per cell.
vec2 drops(vec2 p, float t) {
	vec2 s = vec2(0.0);
	for (int k = 0; k < 2; k++) {
		vec2 q = p * (0.62 + 0.27 * float(k)) + float(k) * 3.7;
		vec2 c = floor(q);
		float h = h21(c + float(k) * 9.0);
		float life = fract(t * 0.35 + h);
		float turn = floor(t * 0.35 + h);
		vec2 o = c + 0.5 + (vec2(h21(c + turn), h21(c + turn + 5.0)) - 0.5) * 0.3 - q;
		float r = length(o);
		float w = r - life * 0.42;
		s += o / max(r, 0.02) * sin(w * 46.0) * exp(-w * w * 260.0) * (1.0 - life) * smoothstep(0.5, 0.4, r);
	}
	return s;
}

void vertex() { kind = COLOR.r; flat_p = VERTEX.xz; }

void fragment() {
	float t = TIME;
	vec3 up = vec3(0.0, 1.0, 0.0);
	vec2 sl;
	vec3 c;
	float shine;
	if (kind > 0.5) {
		vec2 p = vec2(UV.x * 3.0, UV.y);
		float n = vn(vec2(p.x * 1.6, p.y * 1.1 - t * 2.4));
		float m = vn(vec2(p.x * 3.7, p.y * 2.1 - t * 3.3));
		sl = vec2(n - 0.5, m - 0.5) * 0.35;
		float foam = smoothstep(0.62, 0.86, n * 0.5 + m * 0.5 + 0.22 * abs(UV.x - 0.5));
		c = mix(mix(deep, shoal, 0.55), vec3(0.9, 0.97, 0.98), foam * 0.8);
		shine = 0.9 + foam;
	} else {
		vec2 p = flat_p;
		float r = length(p);
		float px = fwidth(p.x) + fwidth(p.y);
		float near = 1.0 - smoothstep(0.02, 0.12, px);
		sl = (vec2(vn(p * 1.7 + t * 0.22), vn(p * 1.9 - t * 0.19 + 7.0)) - 0.5) * 0.12;
		sl += drops(p, t) * 0.32 * rings * near;
		vec2 q = p + sl * 1.6;
		float depth = smoothstep(6.0, 7.6, r) * (1.0 - smoothstep(9.6, 11.2, r));
		c = mix(shoal, deep, depth);
		// Tiles in rings, their colours laid in slow waves.
		float qr = length(q);
		float row = floor(qr * 2.2);
		float n = floor(row * 5.6) + 6.0;
		float ang = atan(q.y, q.x) / 6.2831853 * n;
		float id = h21(vec2(mod(floor(ang), n), row));
		vec2 cell = abs(vec2(fract(ang), fract(qr * 2.2)) - 0.5);
		float gap = smoothstep(0.42, 0.48, max(cell.x, cell.y));
		c *= mix(1.0, (0.78 + 0.5 * id) * (1.0 - 0.35 * gap), 0.85 * near);
		float ca = 0.0;
		vec2 w = q * 0.9;
		for (int i = 0; i < 3; i++) {
			w += vec2(sin(w.y * 1.3 + t * 0.5), cos(w.x * 1.1 - t * 0.4)) * 0.55;
			ca += 1.0 / (1.0 + 16.0 * abs(sin(w.x) * sin(w.y)));
		}
		ca = pow(ca / 3.0, 1.5);
		c *= 0.85 + ca * 0.9;
		shine = 0.55 + 0.9 * ca + 0.35 * depth;
	}
	ALBEDO = c * 0.75;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(sl.x, 1.0, sl.y, 0.0)).xyz);
	ROUGHNESS = 0.06;
	SPECULAR = 0.5;
	EMISSION = (glow * shine + c * 0.12) * night * 0.8;
}
