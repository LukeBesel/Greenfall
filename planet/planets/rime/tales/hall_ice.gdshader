shader_type spatial;
// [rime-hall] Sawn lake ice for the midwinter hall (hall_props.gd). Opaque, so nothing is ever sorted:
// the depth is a picture inside the block (clouds, fractures and bubbles looked up along the bent
// view ray), and the lamps in the hall shine through the walls as emission worked out from where they hang.
//   COLOR   r chamfer, g baked shade, b seed, a how much light comes through
//   UV      0..1 over a face, UV2 the face's size in metres (0: no edges to find)
//   CUSTOM0 x clearness, y snow on top, z a carved star on the top (1) or front (2), w unused
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 deep : source_color = vec3(0.035, 0.15, 0.33);
uniform vec3 body : source_color = vec3(0.27, 0.53, 0.74);
uniform vec3 milk : source_color = vec3(0.62, 0.78, 0.9);
uniform vec3 frost : source_color = vec3(0.86, 0.93, 1.0);
uniform vec3 warm : source_color = vec3(1.0, 0.66, 0.32);
uniform vec3 ember : source_color = vec3(0.95, 0.33, 0.1);
uniform vec3 lamp_at[5];
uniform float saw = 1.0;
uniform float inner = 0.05;  // the ice's own faint light at night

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

// A sheet of fracture inside the ice, seen as a thin bright line where it meets the look-up point.
float seam(vec3 p, vec3 dir, float bend) {
	float s = dot(p, dir) + bend;
	float w = max(0.012, fwidth(s) * 1.2);
	return (1.0 - smoothstep(0.0, w, abs(fract(s) - 0.5))) * min(1.0, 0.016 / w);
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
	vec3 q = op + vec3(seed * 37.0, seed * 91.0, seed * 53.0);
	float nv = clamp(dot(n, v), 0.0, 1.0);
	float fres = pow(1.0 - nv, 3.0);
	vec3 r = refract(-v, n, 0.76);
	float px = length(fwidth(op));
	float fine = 1.0 - smoothstep(0.012, 0.05, px);

	// Inside.
	float cloud = vn3((q + r * 0.22) * vec3(1.7, 2.6, 1.7));
	float cloud2 = vn3((q + r * 0.6) * 3.4 + 9.0);
	float bend = vn3(q * 1.9 + 4.0);
	vec3 tilt = normalize(vec3(sin(seed * 40.0), 0.35, cos(seed * 40.0)));
	float cr = seam(q + r * 0.16, tilt * 0.9, bend * 0.55) * smoothstep(0.38, 0.62, cloud2);
	cr += 0.6 * seam(q + r * 0.5, tilt.zyx * vec3(-0.7, 0.5, 0.7), bend * 0.8) * smoothstep(0.4, 0.65, cloud);
	float bub = smoothstep(0.8, 0.93, vn3((q + r * 0.1) * vec3(30.0, 11.0, 30.0))) * smoothstep(0.5, 0.75, cloud) * fine;
	float clear = kind.x;
	float milky = clamp((fract(seed * 7.3) * 0.75 + (cloud - 0.45) * 0.9) * (1.0 - clear * 0.85), 0.0, 1.0);
	vec3 col = mix(deep, body, clamp(0.16 + 0.5 * cloud2 * cloud + 0.18 * fract(seed * 3.7) + clear * 0.12, 0.0, 1.0));
	col = mix(col, milk, milky * 0.55);
	col = mix(col, frost, clamp(cr * 0.5 + bub * 0.4, 0.0, 0.7));

	// The surface: saw strokes on the upright faces, rime along the edges, snow on what looks up.
	float upright = 1.0 - smoothstep(0.35, 0.6, abs(n.y));
	float along = abs(n.x) > abs(n.z) ? op.z : op.x;
	float stroke = (op.y + along * (seed - 0.5) * 0.22 + (vn3(q * vec3(1.2, 9.0, 1.2)) - 0.5) * 0.035) * 26.0;
	float groove = abs(fract(stroke) - 0.5) * 2.0;
	float sawn = upright * saw * fine * smoothstep(0.3, 0.62, vn3(q * vec3(2.1, 5.0, 2.1) + 3.0)) * (1.0 - clear * 0.7);
	float grit = vn3(q * 24.0);
	vec2 rim = min(UV, 1.0 - UV) * UV2;
	float edge = UV2.x > 0.0 ? 1.0 - smoothstep(0.0, 0.05 + 0.09 * bend, min(rim.x, rim.y) + (grit - 0.5) * 0.03) : 0.0;
	edge = max(edge * 0.6, COLOR.r);
	float rime = clamp(edge * 0.62 + sawn * (1.0 - groove) * 0.2 + sawn * 0.08 + fres * 0.35, 0.0, 1.0);
	float top = smoothstep(0.35, 0.8, n.y + (vn3(q * 2.3) - 0.5) * 0.7 + (grit - 0.5) * 0.25) * step(0.2, n.y) * kind.y;
	float cut = 0.0;
	if (kind.z > 0.5) {
		bool lie = kind.z < 1.5;
		if (lie ? n.y > 0.9 : n.z > 0.9) {
			cut = star((UV - 0.5) * UV2 / (min(UV2.x, UV2.y) * 0.36));
			top *= 1.0 - 0.75 * (1.0 - smoothstep(0.38, 0.5, length((UV - 0.5) * UV2) / min(UV2.x, UV2.y)));
		}
	}
	col = mix(col, frost, rime);
	col = mix(col, frost, top * 0.92);
	col = mix(col, vec3(0.95, 0.98, 1.0), cut);
	col *= 0.86 + 0.2 * grit;
	col *= COLOR.g;

	vec3 bump = vec3(0.0, (fract(stroke) - 0.5) * 0.34 * sawn, 0.0);
	bump += (vec3(bend, cloud2, grit) - 0.5) * vec3(0.1, 0.07, 0.1) * fine;
	NORMAL = normalize((VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * normalize(n + bump), 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = clamp(mix(0.13 + 0.16 * grit + sawn * 0.25 + milky * 0.12, 0.85, max(top, edge * 0.7)), 0.08, 1.0);
	SPECULAR = 0.5;
	vec3 e = mix(deep, body, 0.45) * inner * (1.0 - fres) * (0.5 + cloud) + frost * cut * 0.14;

	// The lamps: straight on the faces that look at them, through the ice on those that look away.
	if (lamps_a.x + lamps_a.y + lamps_a.z + lamps_a.w + lamp_e > 0.001) {
		vec3 lit = vec3(0.0);
		for (int k = 0; k < 5; k++) {
			float on_k = k < 4 ? lamps_a[k] : lamp_e;
			vec3 to = lamp_at[k] - op;
			float d2 = dot(to, to);
			float nl = dot(n, to) / sqrt(d2);
			float face = max(nl, 0.0) * 1.0 + 0.05;
			float through = smoothstep(0.25, -0.35, nl) * COLOR.a;
			float near = 1.0 / (1.0 + d2 * 0.22);
			float far = 1.0 / (1.0 + d2 * 0.075);
			lit += on_k * (warm * face * near * (0.35 + col * 0.9) * 1.25 + mix(ember, warm, clamp(far * 2.4, 0.0, 1.0)) * through * far * 1.5);
		}
		// Clouds hold the light, fractures catch it, rime and snow outside hide it.
		float glow = (0.55 + 0.75 * cloud * (0.5 + cloud2)) * (0.72 + 0.56 * fract(seed * 5.1)) + cr * 0.5;
		e += lit * glow * (1.0 - 0.45 * edge) * (1.0 - 0.8 * top) * mix(0.75, 1.0, nv) * COLOR.g;
	}
	EMISSION = e;
}
