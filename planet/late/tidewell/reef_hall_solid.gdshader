shader_type spatial;
// [late works] Everything solid of the Reef Hall in one material. UV2.x says what it is: 0 paint, 1 laminated timber,
// 2 deck boards, 3 shell concrete, 4 roof planking; UV2.y 1 where the tanks throw ripples of light. COLOR rgb its colour.
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform float night = 0.0;
uniform vec3 hole_a = vec3(0.0);   // x, z, radius: openings in the roof
uniform vec3 hole_b = vec3(0.0);
varying vec3 lp;
varying vec3 wn;
varying flat vec2 made;
float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }
// Slow nets of light, as at the bottom of a pool.
float ripple(vec2 p, float t) {
	mat3 m = mat3(vec3(-2, -1, 2), vec3(3, -2, 1), vec3(1, 2, 2));
	vec3 a = m * vec3(p, t) * 0.5;
	vec3 b = m * a * 0.4;
	vec3 c = m * b * 0.3;
	float d = min(min(length(0.5 - fract(a)), length(0.5 - fract(b))), length(0.5 - fract(c)));
	return min(pow(d, 6.0) * 22.0, 1.6);
}

void vertex() { lp = VERTEX; wn = NORMAL; made = UV2; }

void fragment() {
	bool roof = made.x < 1.5 || made.x > 3.5;
	if (roof && lp.y > 6.4 && (lp.y < 9.4 && length(lp.xz - hole_a.xy) < hole_a.z || lp.y < 9.35 && length(lp.xz - hole_b.xy) < hole_b.z)) { discard; }
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	float dist = length(VERTEX);
	float close = 1.0 - smoothstep(10.0, 34.0, dist);
	vec3 an = abs(wn);
	float rough = 0.5;
	float spec = 0.4;
	float h = 0.0;
	if (made.x < 0.5) {                      // paint
		c *= 0.94 + 0.1 * vn(lp.xz * 3.0 + lp.y * 2.0);
		rough = 0.38;
	} else if (made.x < 1.5) {               // laminated timber: long grain, fine glue lines
		float g = vn(vec2(UV.x * 0.9, UV.y * 26.0 + lp.y * 2.0)) * 0.6 + vn(vec2(UV.x * 2.6 + 9.0, UV.y * 80.0)) * 0.4;
		float lam = abs(fract(UV.y / 0.075) - 0.5) * 2.0;
		float w = fwidth(UV.y / 0.075);
		float line = smoothstep(0.86 - w, 1.0, lam) * clamp(1.0 - w * 1.6, 0.0, 1.0);
		float board = h21(vec2(floor(UV.y / 0.075), floor(UV.x / 2.7 + UV.y * 3.0)));
		c *= mix(1.0, 0.78 + 0.42 * g, 0.35 + 0.65 * close) * mix(1.0, 0.92 + 0.16 * board, clamp(1.0 - w, 0.0, 1.0)) * (1.0 - 0.3 * line);
		rough = 0.55;
	} else if (made.x < 2.5) {               // deck boards, across the pier
		const float B = 0.21;
		float k = floor(UV.y / B);
		float x = UV.x + h21(vec2(k, 3.0)) * 3.0;
		float seed = h21(vec2(k, floor(x / 3.4)));
		vec2 e = vec2(abs(fract(x / 3.4) - 0.5) * 3.4, abs(fract(UV.y / B) - 0.5) * B);
		float w = fwidth(UV.y);
		float gap = max(smoothstep(B * 0.5 - 0.012 - w, B * 0.5 - 0.004, e.y), smoothstep(1.7 - 0.012 - w, 1.7 - 0.002, e.x)) * clamp(1.0 - w * 9.0, 0.0, 1.0);
		float g = vn(vec2(UV.x * 1.2 + seed * 30.0, UV.y * 38.0)) * 0.6 + vn(vec2(UV.x * 5.0, UV.y * 90.0 + seed * 9.0)) * 0.4;
		c *= (0.74 + 0.4 * seed) * mix(1.0, 0.78 + 0.44 * g, 0.3 + 0.7 * close);
		c = mix(c, c * vec3(0.8, 0.86, 0.84), vn(lp.xz * 0.35) * 0.6);
		c = mix(c, vec3(0.018, 0.02, 0.018), gap * 0.88);
		h = -gap * 0.012 + g * 0.0015;
		rough = 0.72;
	} else if (made.x < 3.5) {               // shell concrete: pale, with chips of shell ground open
		vec2 p = an.y > max(an.x, an.z) ? lp.xz : (an.x > an.z ? lp.zy : lp.xy);
		float cloud = vn(p * 0.7) * 0.5 + vn(p * 2.3 + 4.0) * 0.3 + vn(p * 9.0) * 0.2;
		c *= 0.8 + 0.3 * cloud;
		vec2 q = p * 13.0;
		vec2 cell = floor(q);
		vec2 o = fract(q) - 0.5 - (vec2(h21(cell), h21(cell + 7.0)) - 0.5) * 0.5;
		float s = h21(cell + 31.0);
		float chip = smoothstep(0.3 * s, 0.3 * s - 0.09, length(o * vec2(1.0, 1.0 + s))) * step(0.35, s) * (1.0 - smoothstep(6.0, 17.0, dist));
		vec3 cc = s < 0.6 ? vec3(0.85, 0.82, 0.76) : (s < 0.78 ? vec3(0.62, 0.36, 0.3) : (s < 0.9 ? vec3(0.2, 0.42, 0.42) : vec3(0.3, 0.27, 0.25)));
		c = mix(c, cc * 0.8, chip * 0.5);
		// The tide has been here: a green-grey line above the water.
		float foot = (1.0 - smoothstep(0.2, 0.36, lp.y + (vn(p * 2.1) - 0.5) * 0.12)) * step(an.y, 0.75) * (1.0 - made.y);
		c = mix(c, vec3(0.1, 0.15, 0.115), foot * 0.72);
		// The floor inside: large slabs, honed.
		if (an.y > 0.9 && made.y > 0.5 && lp.y < 0.9) {
			vec2 j = abs(fract(p / vec2(2.4, 2.4)) - 0.5) * 2.4;
			float w = fwidth(p.x) + fwidth(p.y);
			c *= 1.0 - 0.45 * smoothstep(1.2 - 0.012 - w, 1.2, max(j.x, j.y)) * clamp(1.0 - w * 6.0, 0.0, 1.0);
			rough = 0.24;
			spec = 0.5;
		} else {
			rough = 0.75;
		}
	} else {                                 // roof planking: long boards along the keel
		float g = vn(vec2(UV.x * 0.8, UV.y * 30.0)) * 0.55 + vn(vec2(UV.x * 3.0, UV.y * 90.0)) * 0.45;
		float k = floor(UV.y / 0.26);
		float x = UV.x + h21(vec2(k, floor(COLOR.r * 90.0))) * 4.0;
		float seed = h21(vec2(floor(x / 4.2), k + COLOR.g * 37.0));
		float w = fwidth(UV.y);
		float gap = smoothstep(0.12 - w, 0.13, abs(fract(UV.y / 0.26) - 0.5) * 0.26) * clamp(1.0 - w * 5.0, 0.0, 1.0);
		c *= (0.8 + 0.32 * seed) * mix(1.0, 0.8 + 0.4 * g, 0.3 + 0.7 * close) * (1.0 - 0.55 * gap);
		c = mix(c, vec3(dot(c, vec3(0.33))) * vec3(1.05, 1.0, 0.92), 0.22);
		rough = 0.62;
	}
	if (h != 0.0) {
		vec3 dx = dFdx(VERTEX);
		vec3 dy = dFdy(VERTEX);
		vec3 r1 = cross(dy, NORMAL);
		vec3 r2 = cross(NORMAL, dx);
		float det = dot(dx, r1);
		NORMAL = normalize(abs(det) * NORMAL - sign(det) * (dFdx(h) * r1 + dFdy(h) * r2) * close);
	}
	ALBEDO = c * 0.9;
	ROUGHNESS = rough;
	SPECULAR = spec;
	// Light through moving water, on the floor most of all. Faint by day, all over the hall by night.
	vec3 e = vec3(0.0);
	if (made.y > 0.5) {
		vec2 p = an.y > 0.6 ? lp.xz : (an.x > an.z ? lp.zy : lp.xy) * vec2(1.0, 0.7);
		float r = ripple(p * 0.34, TIME * 0.11) * 0.75 + ripple(p * 0.21 + 3.7, TIME * 0.08) * 0.5;
		float up = mix(0.4, 1.0, step(0.6, an.y));
		float near = lp.y < 0.95 ? 1.0 : 0.62;
		e = mix(vec3(0.6, 0.95, 0.9) * 0.3, vec3(0.16, 0.62, 0.66) * 0.95, night) * r * up * near * (0.25 + c * 1.5);
		e += c * vec3(0.3, 0.42, 0.4) * night * 0.42;
	} else {
		// Outside: warm light from the pier's lamps low down, so that nothing stands on a dark foot.
		e = c * mix(vec3(0.95, 0.62, 0.36), vec3(0.2, 0.55, 0.6), smoothstep(1.2, 7.0, lp.y)) * night * mix(0.3, 0.32, smoothstep(1.0, 8.0, lp.y));
	}
	EMISSION = e;
}
