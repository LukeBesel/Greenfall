shader_type spatial;
// [rime-hall] Sawn lake ice for the midwinter hall (hall_props.gd). Opaque, so nothing is ever sorted:
// the depth is a picture inside the block (clouds, fractures and bubbles looked up along the bent
// view ray), and the lamps in the hall shine through the walls as emission worked out from where they hang.
//   COLOR   r chamfer, g baked shade, b seed, a how much light comes through
//   UV      0..1 over a face, UV2 the face's size in metres (0: no edges to find)
//   CUSTOM0 x clearness, y snow on top, z a carved star on the top (1) or front (2) or a window (3),
//           w 1 part of the hall, 2 the same with its roof on
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 deep : source_color = vec3(0.035, 0.15, 0.33);
uniform vec3 body : source_color = vec3(0.27, 0.53, 0.74);
uniform vec3 milk : source_color = vec3(0.62, 0.78, 0.9);
uniform vec3 frost : source_color = vec3(0.86, 0.93, 1.0);
uniform vec3 warm : source_color = vec3(1.0, 0.66, 0.32);
uniform vec3 ember : source_color = vec3(1.0, 0.5, 0.17);
uniform vec3 lamp_at[5];
uniform float saw = 1.0;
uniform float inner = 0.2;  // the ice's own faint light at night

instance uniform vec4 lamps_a = vec4(0.0);
instance uniform float lamp_e = 0.0;

varying vec3 op;
varying vec3 on;
varying vec3 eye;
varying vec4 kind;

float h31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float vn3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// A flat of fracture inside the ice: a thin bright line, and a veil that fades off to one side of it.
float seam(vec3 p, vec3 dir, float bend, float veil) {
	float s = dot(p, dir) + bend;
	float w = max(0.01, fwidth(s) * 1.2);
	float f = fract(s) - 0.5;
	float line = (1.0 - smoothstep(0.0, w, abs(f))) * min(1.0, 0.016 / w);
	return line + step(0.0, f) * exp(-f * 11.0) * 0.32 * veil;
}

// Six arms with two pairs of twigs each, 1 in the groove. q in units of the arm's length.
float star(vec2 q) {
	float a = atan(q.y, q.x);
	float s = PI / 3.0;
	a = mod(a + s * 0.5, s) - s * 0.5;
	vec2 r = vec2(cos(a), abs(sin(a))) * length(q);
	float d = r.y + max(0.0, r.x - 1.0);
	for (int k = 0; k < 2; k++) {
		vec2 t = r - vec2(0.42 + 0.27 * float(k), 0.0);
		float l = clamp(dot(t, vec2(0.6, 0.8)), 0.0, 0.3 - 0.1 * float(k));
		d = min(d, length(t - vec2(0.6, 0.8) * l));
	}
	return 1.0 - smoothstep(0.035, 0.06, d);
}

void vertex() {
	op = VERTEX;
	on = NORMAL;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	kind = CUSTOM0;
}

void fragment() {
	vec3 n = normalize(on);
	vec3 v = normalize(eye - op);
	float seed = COLOR.b;
	float seed2 = fract(seed * 7.31);
	float seed3 = fract(seed * 23.7);
	bool hall = kind.w > 0.5;
	vec3 q = op + vec3(seed, seed2, seed3) * 19.0;
	float nv = clamp(dot(n, v), 0.0, 1.0);
	float fres = pow(1.0 - nv, 3.0);
	vec3 r = refract(-v, n, 0.76);
	float px = length(fwidth(op));
	float fine = 1.0 - smoothstep(0.012, 0.05, px);

	// The room inside sees little of the sky.
	float room = 0.0;
	if (kind.w > 1.5) {
		float under = op.y < 2.55 ? step(abs(op.x), 3.3) : step(length(vec2(abs(op.x) + 1.0, op.y - 2.55)), 4.34);
		room = under * step(abs(op.z), 5.88);
	}

	// Inside.
	float cloud = vn3((q + r * 0.22) * vec3(1.5, 2.3, 1.5));
	float cloud2 = vn3((q + r * 0.55) * 3.7 + 9.0);
	float wisp = vn3((q + r * 0.35) * vec3(7.0, 3.0, 7.0) + cloud * 3.0);
	float bend = vn3(q * 1.9 + 4.0);
	float body_m = cloud * 0.5 + cloud2 * 0.3 + wisp * 0.2;
	vec3 tilt = normalize(vec3(sin(seed * 40.0), 0.45 - seed2, cos(seed * 40.0)));
	float cr = seam(q + r * 0.14, tilt * 0.62, bend * 0.09, wisp) * smoothstep(0.42, 0.66, cloud2 * 0.6 + cloud * 0.4);
	cr += 0.6 * seam(q + r * 0.45, normalize(tilt.zxy + vec3(0.2, -0.5, 0.1)) * 0.8, bend * 0.12, cloud) * smoothstep(0.45, 0.7, wisp * 0.5 + bend * 0.5);
	float clear = kind.x;
	float milky = clamp((seed2 * 0.8 + (cloud - 0.5) * 1.1) * (1.0 - clear * 0.85), 0.0, 1.0);
	vec3 col = mix(deep, body, clamp(body_m * 1.1 - 0.22 + 0.22 * seed3 + clear * 0.12, 0.0, 1.0));
	col = mix(col, milk, milky * 0.42);
	col = mix(col, frost, clamp(cr * 0.55, 0.0, 0.6));

	// The surface: saw strokes on the upright faces, rime along the edges, snow on what looks up.
	float upright = 1.0 - smoothstep(0.35, 0.6, abs(n.y));
	float along = abs(n.x) > abs(n.z) ? op.z : op.x;
	float stroke = (op.y + along * (seed3 - 0.5) * 0.24 + (vn3(q * vec3(1.2, 7.0, 1.2)) - 0.5) * 0.05) * 21.0;
	float groove = abs(fract(stroke) - 0.5) * 2.0;
	float sawn = upright * saw * fine * smoothstep(0.42, 0.75, vn3(q * vec3(2.1, 5.0, 2.1) + 3.0)) * (1.0 - clear * 0.7) * (1.0 - 0.6 * room);
	float grit = vn3(q * 24.0) * 0.6 + vn3(q.zxy * 51.0) * 0.4;
	vec2 rim = min(UV, 1.0 - UV) * UV2;
	float in_m = UV2.x > 0.0 ? min(rim.x, rim.y) : 0.2;  // metres to the face's nearest edge
	float edge = 1.0 - smoothstep(0.0, 0.03 + 0.09 * bend, in_m + (grit - 0.5) * 0.04);
	float patchy = smoothstep(0.3, 0.7, vn3(q * 3.1 + 21.0));
	edge = max(edge * 0.5, COLOR.r) * mix(1.0, 0.25 + 0.75 * patchy, kind.w);
	float rime = clamp(edge * (hall ? 0.3 : 0.55) + sawn * (1.0 - groove) * 0.16 + sawn * 0.05 + fres * 0.22, 0.0, 1.0);
	float top = smoothstep(0.35, 0.8, n.y + (vn3(q * 2.3) - 0.5) * 0.7 + (grit - 0.5) * 0.3) * step(0.2, n.y) * kind.y;
	float cut = 0.0;
	if (kind.z > 0.5 && kind.z < 2.5) {
		bool lie = kind.z < 1.5;
		if (lie ? n.y > 0.9 : n.z > 0.9) {
			cut = star((UV - 0.5) * UV2 / (min(UV2.x, UV2.y) * 0.36));
			top *= 1.0 - 0.75 * (1.0 - smoothstep(0.38, 0.5, length((UV - 0.5) * UV2) / min(UV2.x, UV2.y)));
		}
	}
	col = mix(col, frost * 0.8, rime);
	col = mix(col, frost * 0.86, top * 0.92);
	col = mix(col, vec3(0.95, 0.98, 1.0), cut);
	col *= 0.84 + 0.24 * grit;

	float shade = COLOR.g * (1.0 - 0.45 * room);
	col *= shade;

	vec3 bump = vec3(0.0, (fract(stroke) - 0.5) * 0.2 * sawn, 0.0);
	bump += (vec3(bend, cloud2, grit) - 0.5) * vec3(0.12, 0.08, 0.12) * fine;
	NORMAL = normalize((VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * normalize(n + bump), 0.0)).xyz);
	vec3 skin = col * mix(hall ? 0.64 : 0.82, 0.22, room);
	ROUGHNESS = clamp(mix(0.13 + 0.16 * grit + sawn * 0.25 + milky * 0.12, 0.85, max(top, edge * 0.6)), hall ? 0.38 : 0.08, 1.0);  // (the hall's own glints come from its lamps, below)
	SPECULAR = hall ? 0.12 : 0.5;
	// Night light gathered in the ice: blue, stronger towards the head of a loose block.
	float gather = hall ? 0.95 + 0.6 * seed3 : (upright > 0.5 ? 0.9 + 2.4 * UV.y * UV.y : 1.0) * (1.0 + clear * 1.3);
	vec3 e = mix(deep, body, 0.2 + 0.6 * body_m) * inner * gather * (1.0 - fres * 0.6) * (0.35 + 1.3 * body_m) * (1.0 - top) * (1.0 + 0.9 * room);
	e += hall ? vec3(0.02, 0.05, 0.075) * edge : vec3(0.0);
	e += room * (vec3(0.05, 0.13, 0.19) * fres + vec3(0.03, 0.075, 0.1) * edge);
	e += frost * (cut * (hall ? 0.45 : 0.16) + cr * (hall ? 0.03 : 0.12) + top * (hall ? 0.02 : 0.1));

	// The lamps: straight on the faces that look at them, through the ice on those that look away.
	if (lamps_a.x + lamps_a.y + lamps_a.z + lamps_a.w + lamp_e > 0.001) {
		vec3 direct = vec3(0.0);
		vec3 through = vec3(0.0);
		vec3 glint = vec3(0.0);
		vec3 nb = normalize(n + bump);
		for (int k = 0; k < 5; k++) {
			float on_k = k < 4 ? lamps_a[k] : lamp_e;
			vec3 to = lamp_at[k] - op;
			float d2 = dot(to, to);
			float nl = dot(n, to) / sqrt(d2);
			direct += on_k * warm * max(nl, 0.0) / (1.0 + d2 * 0.3);
			vec3 h = normalize(to / sqrt(d2) + v);
			glint += on_k * warm * pow(max(dot(nb, h), 0.0), 70.0) * step(0.0, nl) * 1.3 / (1.0 + d2 * 0.12);
			// Seen from the room the ice keeps its blue and only glows round each lamp.
			float far = 1.0 / (1.0 + d2 * mix(0.13, 0.3, room));
			far *= sqrt(far);
			vec3 tone = mix(mix(vec3(0.62, 0.25, 0.08), ember, smoothstep(0.02, 0.14, far)), warm, smoothstep(0.08, 0.5, far));
			tone = mix(tone, vec3(1.0, 0.68, 0.34), room);
			through += on_k * tone * far * mix(smoothstep(0.3, -0.4, nl), 0.45 + 0.55 * abs(nl), room);
		}
		// A block lights up from its heart: clouds hold the light, seams catch it, the edges stay dark.
		float heart = mix(0.42, 1.0, smoothstep(0.0, 0.24, in_m)) * (1.0 - 0.55 * COLOR.r);
		float glow = COLOR.a * heart * (mix(0.25, 0.6, room) + mix(2.4, 1.1, room) * body_m * body_m + cr * 0.7) * mix(0.3, 1.4, seed2) * (1.0 - 0.85 * top) * mix(0.7, 1.0, nv);
		if (kind.z > 2.5) {
			glow = mix(1.0 + 0.5 * cloud, 0.12, room);  // a window shows the lit room itself
		}
		vec3 lit = through * glow * mix(4.4, 2.0, room);
		lit *= 1.0 + 0.9 * smoothstep(5.7, 6.1, abs(op.z)) * (1.0 - room);  // the end walls stand furthest from the lamps
		lit += direct * (0.06 + 0.7 * rime + 0.4 * milky * cloud + 0.8 * top) * mix(0.9, 0.5, room);
		lit += glint * (1.0 - 0.8 * top) * (0.6 + 0.8 * grit);
		float lum = dot(lit, vec3(0.33));
		// Where the flame shines through, the night's blue is lost in it.
		float drown = clamp(lum * mix(1.25, 0.9, room), 0.0, 0.85);
		if (!OUTPUT_IS_SRGB) {
			// Forward+ keeps the brightness that Compatibility clips: less of it, deeper in colour,
			// and more of the blue drowned, or the two mix to pink.
			drown = min(drown * 1.5, 0.94);
			lit = pow(lit, vec3(1.0, 1.12, 1.3)) * mix(0.6, 0.5, room);
		}
		skin *= 1.0 - drown * (OUTPUT_IS_SRGB ? 0.8 : 1.0);
		lit = mix(lit, vec3(2.6, 2.1, 1.5) * clamp(lum, 0.0, 1.0), cut);  // the star lets more through
		lit *= 1.0 - 0.5 * float(kind.z > 1.5 && kind.z < 2.5) * (1.0 - cut);
		e = e * (1.0 - drown) + lit / (1.0 + lum * 0.45) * COLOR.g;
	}
	ALBEDO = skin;
	EMISSION = e;
}
