shader_type spatial;
// [late works] The Hanging Gardens' iron: old foundry paint over plate, chipped to steel and rust at the edges,
// rivets along the plates' edges (UV: metres from the middle of the face, UV2: the face's size), chequer plate on
// the decks, moss on what lies level once the garden is grown. CUSTOM0: colour and kind (hanging_gardens_geo.gd).
// By night the garden's lamps are counted here, so every one of them lights the iron round it.
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D plate : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rust : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float moss = 0.0;
uniform float night = 0.0;
uniform vec4 lamps[48];
uniform int lamp_n = 0;
uniform vec3 warm : source_color = vec3(1.0, 0.72, 0.46);
varying vec3 op;
varying vec3 on;
varying vec4 cust;

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }

float lamplight(vec3 p, vec3 n) {
	float s = 0.0;
	for (int i = 0; i < lamp_n; i++) {
		vec3 d = lamps[i].xyz - p;
		float l = length(d);
		float k = clamp(1.0 - l / lamps[i].w, 0.0, 1.0);
		s += k * k * (0.25 + 0.75 * max(dot(n, d / max(l, 0.01)), 0.0));
	}
	return s / (1.0 + 0.3 * s);
}

void vertex() { op = VERTEX; on = NORMAL; cust = CUSTOM0; }

void fragment() {
	vec3 nn = normalize(on);
	vec3 a = abs(nn);
	vec2 p = a.y > max(a.x, a.z) ? op.xz : (a.x > a.z ? op.zy : op.xy);
	float px = max(length(dFdx(p)), length(dFdy(p)));
	float pt = dot(texture(plate, p * 0.6).rgb, vec3(0.4, 0.4, 0.2));
	vec3 rt = texture(rust, p * 0.45).rgb;
	float big = vn(p * 0.9) * 0.6 + vn(p * 3.1 + 5.0) * 0.4;
	float fine = vn(p * 15.0);
	float walk = step(0.4, cust.a) * step(cust.a, 0.6);
	vec3 c = pow(cust.rgb, vec3(2.2));
	float s = fract((op.x + op.y + op.z) * 1.1);
	c = mix(c, vec3(0.018), step(0.8, cust.a) * smoothstep(0.48, 0.52, s) * (1.0 - smoothstep(0.98, 1.0, s)));
	c *= 0.72 + 0.4 * big + 0.35 * (pt - 0.4);
	// Paint gone at the edges, and here and there on the faces.
	float gone = clamp(smoothstep(0.7, 0.9, COLOR.r * (0.35 + 0.8 * vn(p * 5.0 + 3.0))) + smoothstep(0.78, 0.9, big + fine * 0.14) * 0.6, 0.0, 1.0);
	c = mix(c, rt * vec3(0.62, 0.5, 0.44), gone);
	// Rust running down the walls.
	float run = smoothstep(0.6, 0.9, vn(vec2((op.x + op.z) * 6.0, op.y * 0.45))) * (1.0 - smoothstep(0.3, 0.6, a.y));
	c = mix(c, c * vec3(0.7, 0.45, 0.33), run * 0.5);
	float h = (pt - 0.4) * 0.006 - gone * 0.003;
	float shine = 0.0;
	// Rivets.
	if (cust.a < 0.2 && min(UV2.x, UV2.y) > 0.27 && px < 0.06) {
		vec2 e = UV2 * 0.5 - abs(UV);
		const float IN = 0.095;
		vec2 along = (fract(UV / 0.27) - 0.5) * 0.27;
		float r1 = UV2.y > 0.6 ? length(vec2(e.x - IN, along.y)) : 1.0;
		float r2 = UV2.x > 0.6 ? length(vec2(e.y - IN, along.x)) : 1.0;
		float r = min(r1, r2);
		float vis = 1.0 - smoothstep(0.02, 0.06, px);
		float dome = 1.0 - smoothstep(0.0, 0.042, r);
		h += sqrt(max(dome, 0.0)) * 0.028 * vis;
		c *= 1.0 - 0.45 * vis * smoothstep(0.03, 0.044, r) * (1.0 - smoothstep(0.044, 0.075, r));
		shine = step(r, 0.034) * vis;
		c = mix(c, c * 1.35 + 0.01, shine);
	}
	// Chequer plate: raised lozenges, joints between the sheets.
	if (walk > 0.5) {
		vec2 q = p / 0.14;
		vec2 id = floor(q);
		vec2 f = fract(q) - 0.5;
		float w = mod(id.x + id.y, 2.0);
		f = w > 0.5 ? vec2(f.x + f.y, f.x - f.y) * 0.707 : vec2(f.x - f.y, f.x + f.y) * 0.707;
		float loz = 1.0 - smoothstep(0.7, 1.0, length(f / vec2(0.46, 0.13)));
		float vis = 1.0 - smoothstep(0.015, 0.05, px);
		vec2 jd = abs(fract(p / vec2(2.0, 1.25)) - 0.5) * vec2(2.0, 1.25);
		float joint = 1.0 - smoothstep(0.012, 0.03 + px, min(1.0 - jd.x, 0.625 - jd.y));
		c *= 1.0 - 0.6 * joint * (1.0 - smoothstep(0.03, 0.12, px));
		c = mix(c, c * 1.5 + 0.012, loz * vis * 0.6);
		h += loz * vis * 0.01 - joint * 0.02;
		c *= 0.86 + 0.28 * h21(floor(p / vec2(2.0, 1.25)));
	}
	// Moss on level tops, creeping a little over the edge.
	float level = smoothstep(0.45, 0.8, nn.y);
	float mk = moss * smoothstep(0.46, 0.62, vn(op.xz * 0.8 + op.y) * 0.65 + vn(op.xz * 4.7) * 0.35 + COLOR.r * 0.1) * level * mix(0.92, 0.3, walk);
	vec3 mc = mix(vec3(0.028, 0.05, 0.012), vec3(0.09, 0.13, 0.028), vn(op.xz * 21.0)) * (0.7 + 0.6 * vn(op.xz * 60.0));
	c = mix(c, mc, mk);
	h += mk * vn(op.xz * 26.0) * 0.02;
	c *= mix(0.6, 1.0, COLOR.g);
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1v = cross(dy, NORMAL);
	vec3 r2v = cross(NORMAL, dx);
	float det = dot(dx, r1v);
	vec3 grad = sign(det) * (dFdx(h) * r1v + dFdy(h) * r2v);
	NORMAL = normalize(abs(det) * NORMAL - grad * (1.0 - smoothstep(14.0, 45.0, length(VERTEX))));
	ALBEDO = max(c, vec3(0.012));
	METALLIC = mix(0.35, 0.1, max(gone, mk));
	ROUGHNESS = mix(mix(0.5 + 0.2 * big, 0.85, gone), 0.95, mk);
	SPECULAR = 0.45;
	AO = COLOR.g;
	// Light thrown back by the warm ground, so nothing under the terraces is black by day.
	EMISSION = c * vec3(1.0, 0.84, 0.7) * mix(1.15 - 0.6 * nn.y, 0.12, night);
	if (night > 0.0) {
		EMISSION += (c + 0.02) * warm * lamplight(op, nn) * night * 5.8;
	}
}
